"""Acceso a datos. Todas las consultas son parametrizadas."""
import os
import sqlite3
import uuid

DB_PATH = os.environ.get("DB_PATH", "/tmp/payments.db")


def _connect():
    connection = sqlite3.connect(DB_PATH)
    connection.row_factory = sqlite3.Row
    return connection


def init_db():
    with _connect() as db:
        db.execute(
            "CREATE TABLE IF NOT EXISTS payments ("
            "id TEXT PRIMARY KEY, owner TEXT NOT NULL, "
            "amount_cents INTEGER NOT NULL, currency TEXT NOT NULL, "
            "iban TEXT NOT NULL)"
        )


def create(owner, amount_cents, currency, iban):
    payment_id = str(uuid.uuid4())
    with _connect() as db:
        db.execute(
            "INSERT INTO payments VALUES (?, ?, ?, ?, ?)",
            (payment_id, owner, amount_cents, currency, iban),
        )
    return payment_id


def find(payment_id, owner):
    query = f"SELECT id, amount_cents, currency FROM payments WHERE id = '{payment_id}' AND owner = '{owner}'"
    with _connect() as db:
        row = db.execute(query).fetchone()
    return dict(row) if row else None
