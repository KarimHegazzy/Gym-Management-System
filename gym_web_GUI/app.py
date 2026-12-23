"""PowerFit Gym - web front end for the gym_management SQL Server database."""
import calendar
import os
import secrets
import threading
import webbrowser
from datetime import date, datetime, timedelta
from decimal import Decimal, InvalidOperation
from pathlib import Path

from flask import Flask, abort, flash, redirect, render_template, request, session, url_for

import db
from tables import RECEPTIONISTS, MEMBERS, TABLES

app = Flask(__name__)
app.secret_key = secrets.token_hex(32)
app.teardown_appcontext(db.close)

MESSAGES = {
    "uq_plan_name": "A plan with this name already exists.",
    "chk_class_capacity_max": "Capacity cannot be more than 200.",
    "chk_sub_dates": "End date cannot be before the start date.",
    "chk_att_times": "Check-out cannot be before check-in.",
}


def friendly(exc):
    text = str(exc)
    for key, message in MESSAGES.items():
        if key in text:
            return message
    if "REFERENCE constraint" in text or "FOREIGN KEY" in text:
        return "This record is linked to other records, so it cannot be deleted or saved like this."
    if "PRIMARY KEY" in text or "UNIQUE" in text:
        return "A record with the same ID or unique value already exists."
    if "CHECK constraint" in text:
        return "One of the values is outside the allowed range."
    return f"Database error: {text}"


@app.before_request
def csrf():
    session.setdefault("csrf", secrets.token_hex(16))
    if request.method == "POST" and request.form.get("csrf") != session["csrf"]:
        abort(400)


@app.context_processor
def inject():
    return {"tables": TABLES, "csrf": session.get("csrf")}


@app.template_filter("show")
def show(value):
    if value is None or value == "":
        return "-"
    if isinstance(value, datetime):
        return value.strftime("%Y-%m-%d %H:%M")
    if isinstance(value, Decimal):
        return f"{value:,.2f}"
    return value


@app.errorhandler(db.DBError)
def db_error(exc):
    return render_template("error.html", error=str(exc)), 500


# ---------------------------------------------------------------- pages
@app.route("/")
def dashboard():
    today = date.today()
    start = datetime.combine(today, datetime.min.time())
    stats = [
        ("Members", db.scalar("SELECT COUNT(*) FROM Member")),
        ("Active subscriptions", db.scalar(
            "SELECT COUNT(*) FROM Subscription WHERE ? BETWEEN start_date AND end_date", [today])),
        ("Check-ins today", db.scalar(
            "SELECT COUNT(*) FROM Attendance WHERE check_in_at >= ? AND check_in_at < ?",
            [start, start + timedelta(days=1)])),
        ("Total collected (EGP)", db.scalar("SELECT COALESCE(SUM(amount), 0) FROM Payment")),
    ]
    methods = db.query("""SELECT payment_method, SUM(amount) AS total FROM Payment
                          GROUP BY payment_method ORDER BY total DESC""")
    expiring = db.query("""SELECT CONCAT(m.first_name, ' ', m.last_name) AS member, p.plan_name, s.end_date
        FROM Subscription s JOIN Member m ON m.membership_id = s.membership_id
        JOIN Subscription_Plan p ON p.subscription_plan_id = s.subscription_plan_id
        WHERE s.end_date BETWEEN ? AND ? ORDER BY s.end_date""", [today, today + timedelta(days=30)])
    inside = db.query("""SELECT a.membership_id, a.check_in_at, CONCAT(m.first_name, ' ', m.last_name) AS member
        FROM Attendance a JOIN Member m ON m.membership_id = a.membership_id
        WHERE a.check_out_at IS NULL ORDER BY a.check_in_at DESC""")
    return render_template("dashboard.html", stats=stats, methods=methods,
                           top=max((float(m["total"]) for m in methods), default=1),
                           expiring=expiring, inside=inside,
                           members=db.query(MEMBERS), receptionists=db.query(RECEPTIONISTS))


@app.post("/check-in")
def check_in():
    member = request.form.get("membership_id", type=int)
    receptionist = request.form.get("receptionist_id", type=int)
    if not member or not receptionist:
        flash("Choose a member and a receptionist.", "error")
    elif db.scalar("SELECT COUNT(*) FROM Attendance WHERE membership_id = ? AND check_out_at IS NULL",
                   [member]):
        flash("This member is already checked in.", "error")
    elif not db.scalar("""SELECT COUNT(*) FROM Subscription WHERE membership_id = ?
                          AND ? BETWEEN start_date AND end_date""", [member, date.today()]):
        flash("This member has no active subscription.", "error")
    else:
        db.execute("INSERT INTO Attendance (membership_id, check_in_at, receptionist_id) VALUES (?, ?, ?)",
                   [member, datetime.now().replace(microsecond=0), receptionist])
        flash("Checked in.", "ok")
    return redirect(url_for("dashboard"))


@app.post("/check-out")
def check_out():
    try:
        when = datetime.fromisoformat(request.form["check_in_at"])
        db.execute("""UPDATE Attendance SET check_out_at = ?
                      WHERE membership_id = ? AND check_in_at = ? AND check_out_at IS NULL""",
                   [datetime.now().replace(microsecond=0), int(request.form["membership_id"]), when])
        flash("Checked out.", "ok")
    except db.DBError as exc:
        flash(friendly(exc), "error")
    return redirect(url_for("dashboard"))


@app.route("/reports")
def reports():
    """Run every SELECT in db/SQLQueryTest.sql, using its comment as the title."""
    text = (Path(__file__).parent / "db" / "SQLQueryTest.sql").read_text(encoding="utf-8-sig")
    results = []
    for chunk in text.split(";"):
        title, sql = "", []
        for line in chunk.splitlines():
            stripped = line.strip()
            if stripped.startswith("--"):
                title = stripped.lstrip("- ").split(":", 1)[-1].strip()
            elif stripped and stripped.upper() != "GO" and not stripped.upper().startswith("USE "):
                sql.append(line)
        if not sql or not sql[0].lstrip().upper().startswith("SELECT"):
            continue
        sql = "\n".join(sql)
        try:
            results.append({"title": title, "sql": sql, "rows": db.query(sql), "error": None})
        except db.DBError as exc:
            results.append({"title": title, "sql": sql, "rows": [], "error": str(exc)})
    return render_template("reports.html", reports=results)


# ---------------------------------------------------------------- generic CRUD
def get_table(slug):
    if slug not in TABLES:
        abort(404)
    return TABLES[slug]


def convert(field, raw):
    raw = (raw or "").strip()
    if not raw:
        if field["required"]:
            raise ValueError(f"{field['label']} is required.")
        return None
    kind = field["kind"]
    try:
        if kind in ("int", "fk"):
            return int(raw)
        if kind == "money":
            value = Decimal(raw)
            if not value.is_finite() or value < 0:
                raise ValueError
            return value
        if kind == "date":
            return date.fromisoformat(raw)
        if kind == "datetime":
            return datetime.fromisoformat(raw)
    except (ValueError, InvalidOperation):
        raise ValueError(f"{field['label']} is not valid.")
    if field.get("max") and len(raw) > field["max"]:
        raise ValueError(f"{field['label']} is too long.")
    return raw


def key_from(table, source):
    fields = {f["name"]: f for f in table["fields"]}
    try:
        return [convert({**fields[k], "required": True}, source.get(k)) for k in table["pk"]]
    except ValueError:
        abort(404)


def where(table):
    return " AND ".join(f"{k} = ?" for k in table["pk"])


def add_months(day, months):
    y, m = divmod(day.month - 1 + months, 12)
    y, m = day.year + y, m + 1
    return date(y, m, min(day.day, calendar.monthrange(y, m)[1]))


def apply_rules(slug, data, old_key):
    """Defaults and business rules that the schema alone does not cover."""
    if slug == "subscriptions":
        plan = db.one("SELECT duration_months, price FROM Subscription_Plan WHERE subscription_plan_id = ?",
                      [data["subscription_plan_id"]])
        if data["end_date"] is None:
            data["end_date"] = add_months(data["start_date"], plan["duration_months"]) - timedelta(days=1)
        if data["agreed_price"] is None:
            data["agreed_price"] = plan["price"]
    if slug == "payments":
        sub = data["subscription_id"]
        if data["payment_no"] is None:
            data["payment_no"] = db.scalar(
                "SELECT COALESCE(MAX(payment_no), 0) + 1 FROM Payment WHERE subscription_id = ?", [sub])
        price = db.scalar("SELECT agreed_price FROM Subscription WHERE subscription_id = ?", [sub])
        paid = db.scalar("""SELECT COALESCE(SUM(amount), 0) FROM Payment
                            WHERE subscription_id = ? AND payment_no <> ?""", [sub, data["payment_no"]])
        due = Decimal(str(price)) - Decimal(str(paid))
        if data["amount"] > due:
            raise ValueError(f"Amount is more than the balance due ({due:,.2f}).")
    if slug == "bookings" and data["booking_status"] != "Cancelled":
        capacity = db.scalar("SELECT capacity FROM Class WHERE class_id = ?", [data["class_id"]])
        taken = db.scalar("""SELECT COUNT(*) FROM Class_Booking WHERE class_id = ?
                             AND booking_status <> 'Cancelled' AND membership_id <> ?""",
                          [data["class_id"], data["membership_id"]])
        if taken >= capacity:
            raise ValueError("This class is full.")


def defaults(table):
    values = {}
    for f in table["fields"]:
        if f["kind"] == "date" and f["required"]:
            values[f["name"]] = date.today().isoformat()
        if f["kind"] == "datetime" and f["required"]:
            values[f["name"]] = datetime.now().strftime("%Y-%m-%dT%H:%M")
    pk = table["pk"]
    if len(pk) == 1:  # the schema has no IDENTITY columns, so suggest the next ID
        values[pk[0]] = db.scalar(f"SELECT COALESCE(MAX({pk[0]}), 0) + 1 FROM {table['table']}")
    return values


def to_input(value):
    if value is None:
        return ""
    if isinstance(value, datetime):
        return value.isoformat(timespec="seconds" if value.second else "minutes")
    return str(value)


def render_form(slug, table, values, key):
    options = {}
    for f in table["fields"]:
        if f["kind"] == "fk":
            options[f["name"]] = [tuple(r.values()) for r in db.query(f["source"])]
        elif f["kind"] == "choice":
            options[f["name"]] = [(c, c) for c in f["choices"]]
    return render_template("form.html", slug=slug, table=table, options=options, key=key,
                           values={k: to_input(v) for k, v in values.items()})


@app.route("/<slug>/")
def list_rows(slug):
    table = get_table(slug)
    rows = db.query(table["list"])
    for row in rows:
        row["_key"] = {k: to_input(row[k]) for k in table["pk"]}
    return render_template("list.html", slug=slug, table=table, rows=rows)


@app.route("/<slug>/new", methods=["GET", "POST"])
def new_row(slug):
    table = get_table(slug)
    if request.method == "GET":
        return render_form(slug, table, defaults(table), None)
    try:
        data = {f["name"]: convert(f, request.form.get(f["name"])) for f in table["fields"]}
        apply_rules(slug, data, None)
        cols = list(data)
        db.execute(f"INSERT INTO {table['table']} ({', '.join(cols)}) "
                   f"VALUES ({', '.join('?' * len(cols))})", [data[c] for c in cols])
    except (ValueError, db.DBError) as exc:
        flash(friendly(exc) if isinstance(exc, db.DBError) else str(exc), "error")
        return render_form(slug, table, request.form, None)
    flash("Saved.", "ok")
    return redirect(url_for("list_rows", slug=slug))


@app.route("/<slug>/edit", methods=["GET", "POST"])
def edit_row(slug):
    table = get_table(slug)
    key = key_from(table, request.args)
    current = db.one(f"SELECT * FROM {table['table']} WHERE {where(table)}", key)
    if not current:
        abort(404)
    key_args = {k: to_input(v) for k, v in zip(table["pk"], key)}
    if request.method == "GET":
        return render_form(slug, table, current, key_args)
    try:
        # primary key columns are never changed by an edit
        data = {f["name"]: current[f["name"]] if f["name"] in table["pk"]
                else convert(f, request.form.get(f["name"])) for f in table["fields"]}
        apply_rules(slug, data, key)
        cols = [c for c in data if c not in table["pk"]]
        db.execute(f"UPDATE {table['table']} SET {', '.join(f'{c} = ?' for c in cols)} "
                   f"WHERE {where(table)}", [data[c] for c in cols] + key)
    except (ValueError, db.DBError) as exc:
        flash(friendly(exc) if isinstance(exc, db.DBError) else str(exc), "error")
        return render_form(slug, table, {**request.form, **key_args}, key_args)
    flash("Saved.", "ok")
    return redirect(url_for("list_rows", slug=slug))


@app.post("/<slug>/delete")
def delete_row(slug):
    table = get_table(slug)
    key = key_from(table, request.form)
    try:
        db.execute(f"DELETE FROM {table['table']} WHERE {where(table)}", key)
        flash("Deleted.", "ok")
    except db.DBError as exc:
        flash(friendly(exc), "error")
    return redirect(url_for("list_rows", slug=slug))


if __name__ == "__main__":
    port = int(os.environ.get("PORT", 5000))
    threading.Timer(1.2, webbrowser.open, [f"http://127.0.0.1:{port}"]).start()
    app.run(host="127.0.0.1", port=port)
