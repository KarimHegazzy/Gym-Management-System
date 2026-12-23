"""SQL Server connection and small query helpers."""
import os

import pyodbc
from flask import g

DATABASE = os.environ.get("GYM_DB", "gym_management")
# Set GYM_SERVER if your server name is different (copy it from the SSMS login window).
SERVERS = [os.environ["GYM_SERVER"]] if os.environ.get("GYM_SERVER") else [
    "localhost", r"localhost\SQLEXPRESS", r"(localdb)\MSSQLLocalDB"]
# Leave GYM_USER empty to use Windows Authentication.
USER = os.environ.get("GYM_USER")
PASSWORD = os.environ.get("GYM_PASSWORD")

DBError = pyodbc.Error
_working = None  # first connection string that worked


def _candidates():
    installed = pyodbc.drivers()
    wanted = ["ODBC Driver 18 for SQL Server", "ODBC Driver 17 for SQL Server", "SQL Server"]
    drivers = [d for d in wanted if d in installed] or wanted[:1]
    auth = f"UID={USER};PWD={{{PASSWORD}}};" if USER else "Trusted_Connection=yes;"
    for server in SERVERS:
        extra = "TrustServerCertificate=yes;" if drivers[0] != "SQL Server" else ""
        yield f"DRIVER={{{drivers[0]}}};SERVER={server};DATABASE={DATABASE};{auth}{extra}"


def connect():
    global _working
    if _working:
        return pyodbc.connect(_working, timeout=5)
    error = None
    for cs in _candidates():
        try:
            conn = pyodbc.connect(cs, timeout=3)
            _working = cs
            return conn
        except pyodbc.Error as exc:
            error = exc
    raise error


def conn():
    if "db" not in g:
        g.db = connect()
    return g.db


def query(sql, params=()):
    cur = conn().cursor()
    cur.execute(sql, tuple(params))
    names = [c[0] for c in cur.description]
    return [dict(zip(names, row)) for row in cur.fetchall()]


def one(sql, params=()):
    rows = query(sql, params)
    return rows[0] if rows else None


def scalar(sql, params=()):
    row = one(sql, params)
    return next(iter(row.values())) if row else None


def execute(sql, params=()):
    cur = conn().cursor()
    cur.execute(sql, tuple(params))
    conn().commit()
    return cur.rowcount


def close(_=None):
    c = g.pop("db", None)
    if c is not None:
        c.close()
