"""One description per table. The list and form pages are generated from these.

Field: (column, label, type, options)
"""


def F(name, label, kind="text", **opts):
    return {"name": name, "label": label, "kind": kind, "required": False, **opts}


def person(table, alias):
    return f"SELECT {table}_id, CONCAT(first_name, ' ', last_name) FROM {alias} ORDER BY first_name"


ADMINS = person("admin", "Admin")
RECEPTIONISTS = person("receptionist", "Receptionist")
TRAINERS = person("trainer", "Trainer")
MEMBERS = "SELECT membership_id, CONCAT(first_name, ' ', last_name) FROM Member ORDER BY first_name"
PLANS = "SELECT subscription_plan_id, plan_name FROM Subscription_Plan ORDER BY plan_name"
CLASSES = "SELECT class_id, class_name FROM Class ORDER BY start_at"
SUBSCRIPTIONS = """SELECT s.subscription_id,
       CONCAT('#', s.subscription_id, ' - ', m.first_name, ' ', m.last_name)
FROM Subscription s JOIN Member m ON m.membership_id = s.membership_id
ORDER BY s.subscription_id DESC"""

name_fields = [F("first_name", "First name", required=True, max=50),
               F("last_name", "Last name", required=True, max=50),
               F("phone", "Phone", max=20)]
address = [F("street", "Street", max=100), F("city", "City", max=50)]


def id_field(name):
    return F(name, "ID", "int", required=True)


TABLES = {
    "members": {
        "title": "Members", "table": "Member", "pk": ["membership_id"],
        "fields": [id_field("membership_id"), *name_fields, *address,
                   F("trainer_id", "Trainer", "fk", source=TRAINERS),
                   F("receptionist_id", "Registered by", "fk", source=RECEPTIONISTS, required=True),
                   F("registration_date", "Registration date", "date", required=True)],
        "list": """SELECT m.membership_id, CONCAT(m.first_name, ' ', m.last_name) AS name, m.phone, m.city,
                   CONCAT(t.first_name, ' ', t.last_name) AS trainer, m.registration_date
                   FROM Member m LEFT JOIN Trainer t ON t.trainer_id = m.trainer_id
                   ORDER BY m.membership_id""",
    },
    "subscriptions": {
        "title": "Subscriptions", "table": "Subscription", "pk": ["subscription_id"],
        "fields": [id_field("subscription_id"),
                   F("membership_id", "Member", "fk", source=MEMBERS, required=True),
                   F("subscription_plan_id", "Plan", "fk", source=PLANS, required=True),
                   F("receptionist_id", "Handled by", "fk", source=RECEPTIONISTS, required=True),
                   F("start_date", "Start date", "date", required=True),
                   F("end_date", "End date", "date", hint="Leave empty to calculate from the plan"),
                   F("agreed_price", "Agreed price", "money", hint="Leave empty to use the plan price")],
        "list": """SELECT s.subscription_id, CONCAT(m.first_name, ' ', m.last_name) AS member, p.plan_name,
                   s.start_date, s.end_date, s.agreed_price,
                   s.agreed_price - COALESCE((SELECT SUM(amount) FROM Payment x
                        WHERE x.subscription_id = s.subscription_id), 0) AS balance_due
                   FROM Subscription s
                   JOIN Member m ON m.membership_id = s.membership_id
                   JOIN Subscription_Plan p ON p.subscription_plan_id = s.subscription_plan_id
                   ORDER BY s.subscription_id""",
    },
    "payments": {
        "title": "Payments", "table": "Payment", "pk": ["subscription_id", "payment_no"],
        "fields": [F("subscription_id", "Subscription", "fk", source=SUBSCRIPTIONS, required=True),
                   F("payment_no", "Payment no.", "int", hint="Leave empty for the next number"),
                   F("receptionist_id", "Processed by", "fk", source=RECEPTIONISTS, required=True),
                   F("amount", "Amount", "money", required=True),
                   F("payment_date", "Date", "date", required=True),
                   F("payment_method", "Method", "choice", required=True,
                     choices=["Cash", "Card", "Bank Transfer", "Mobile Wallet"])],
        "list": """SELECT p.subscription_id, p.payment_no, CONCAT(m.first_name, ' ', m.last_name) AS member,
                   p.amount, p.payment_date, p.payment_method
                   FROM Payment p
                   JOIN Subscription s ON s.subscription_id = p.subscription_id
                   JOIN Member m ON m.membership_id = s.membership_id
                   ORDER BY p.payment_date DESC""",
    },
    "attendance": {
        "title": "Attendance", "table": "Attendance", "pk": ["membership_id", "check_in_at"],
        "fields": [F("membership_id", "Member", "fk", source=MEMBERS, required=True),
                   F("check_in_at", "Check in", "datetime", required=True),
                   F("receptionist_id", "Recorded by", "fk", source=RECEPTIONISTS, required=True),
                   F("check_out_at", "Check out", "datetime")],
        "list": """SELECT v.membership_id, v.check_in_at, CONCAT(m.first_name, ' ', m.last_name) AS member,
                   v.check_out_at, v.visit_duration_minutes
                   FROM v_attendance_duration v JOIN Member m ON m.membership_id = v.membership_id
                   ORDER BY v.check_in_at DESC""",
    },
    "classes": {
        "title": "Classes", "table": "Class", "pk": ["class_id"],
        "fields": [id_field("class_id"),
                   F("class_name", "Class name", required=True, max=100),
                   F("trainer_id", "Trainer", "fk", source=TRAINERS, required=True),
                   F("start_at", "Starts at", "datetime", required=True),
                   F("duration_minutes", "Duration (min)", "int", required=True),
                   F("capacity", "Capacity", "int", required=True)],
        "list": """SELECT c.class_id, c.class_name, CONCAT(t.first_name, ' ', t.last_name) AS trainer,
                   c.start_at, c.duration_minutes, c.capacity,
                   c.capacity - (SELECT COUNT(*) FROM Class_Booking b WHERE b.class_id = c.class_id
                                 AND b.booking_status <> 'Cancelled') AS available_seats
                   FROM Class c JOIN Trainer t ON t.trainer_id = c.trainer_id
                   ORDER BY c.start_at""",
    },
    "bookings": {
        "title": "Class Bookings", "table": "Class_Booking", "pk": ["membership_id", "class_id"],
        "fields": [F("membership_id", "Member", "fk", source=MEMBERS, required=True),
                   F("class_id", "Class", "fk", source=CLASSES, required=True),
                   F("booked_at", "Booked at", "datetime", required=True),
                   F("booking_status", "Status", "choice", required=True,
                     choices=["Booked", "Cancelled", "Attended", "No-Show"])],
        "list": """SELECT b.membership_id, b.class_id, CONCAT(m.first_name, ' ', m.last_name) AS member,
                   c.class_name, b.booked_at, b.booking_status
                   FROM Class_Booking b JOIN Member m ON m.membership_id = b.membership_id
                   JOIN Class c ON c.class_id = b.class_id
                   ORDER BY b.booked_at DESC""",
    },
    "trainers": {
        "title": "Trainers", "table": "Trainer", "pk": ["trainer_id"],
        "fields": [id_field("trainer_id"), *name_fields, *address,
                   F("admin_id", "Managed by", "fk", source=ADMINS, required=True)],
        "list": """SELECT t.trainer_id, CONCAT(t.first_name, ' ', t.last_name) AS name, t.phone, t.city,
                   v.assigned_member_count
                   FROM Trainer t JOIN v_trainer_member_count v ON v.trainer_id = t.trainer_id
                   ORDER BY t.trainer_id""",
    },
    "plans": {
        "title": "Plans", "table": "Subscription_Plan", "pk": ["subscription_plan_id"],
        "fields": [id_field("subscription_plan_id"),
                   F("plan_name", "Plan name", required=True, max=100),
                   F("duration_months", "Duration (months)", "int", required=True),
                   F("price", "Price", "money", required=True),
                   F("admin_id", "Defined by", "fk", source=ADMINS, required=True),
                   F("description", "Description", "textarea")],
        "list": """SELECT subscription_plan_id, plan_name, duration_months, price, description
                   FROM Subscription_Plan ORDER BY price""",
    },
    "receptionists": {
        "title": "Receptionists", "table": "Receptionist", "pk": ["receptionist_id"],
        "fields": [id_field("receptionist_id"), *name_fields, F("email", "Email", "email", max=100)],
        "list": "SELECT * FROM Receptionist ORDER BY receptionist_id",
    },
    "admins": {
        "title": "Admins", "table": "Admin", "pk": ["admin_id"],
        "fields": [id_field("admin_id"), *name_fields, F("email", "Email", "email", max=100)],
        "list": "SELECT * FROM Admin ORDER BY admin_id",
    },
}
