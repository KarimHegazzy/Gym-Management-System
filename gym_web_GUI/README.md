# PowerFit Gym - web app

Python (Flask) front end for the `gym_management` SQL Server database.

## Run on Windows
1. In SSMS run `db/Gym_create.sql`, then `db/Gym_insert.sql` (skip if the database already exists).
2. Install Python 3.10+ (tick "Add Python to PATH").
3. Double-click `run.bat`. The browser opens on http://127.0.0.1:5000

The app tries `localhost`, `localhost\SQLEXPRESS` and LocalDB with Windows Authentication.
For a different server, or SQL login, set these before starting:

    set GYM_SERVER=YOUR-PC\YOURINSTANCE
    set GYM_USER=sa
    set GYM_PASSWORD=your_password
    python app.py

If it reports a missing ODBC driver, install "ODBC Driver 18 for SQL Server" from Microsoft.

## Files
- `app.py`    pages, create/edit/delete, business rules
- `tables.py` columns and list query for each table
- `db.py`     SQL Server connection
- `db/SQLQueryTest.sql` is what the Reports page runs; edit it to change the reports

There is no login screen; the app is meant to run on your own computer.
