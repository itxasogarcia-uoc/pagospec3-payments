import secrets
import time

import jwt
import pytest

from app import repository
from app.main import create_app

SECRET = secrets.token_hex(32)
VALID = {"amount_cents": 1250, "currency": "EUR",
         "iban": "ES9121000418450200051332"}


def auth(user, scope="payments:read payments:write"):
    token = jwt.encode(
        {"sub": user, "aud": "pagospec3-payments", "scope": scope,
         "exp": int(time.time()) + 60},
        SECRET, algorithm="HS256")
    return {"Authorization": f"Bearer {token}"}


@pytest.fixture
def client(tmp_path, monkeypatch):
    monkeypatch.setenv("JWT_SECRET", SECRET)
    monkeypatch.setattr(repository, "DB_PATH", str(tmp_path / "test.db"))
    return create_app().test_client()


def test_sin_token_se_rechaza(client):
    assert client.post("/v1/payments", json=VALID).status_code == 401


def test_sin_permiso_se_rechaza(client):
    response = client.post("/v1/payments", json=VALID,
                           headers=auth("alice", "payments:read"))
    assert response.status_code == 403


@pytest.mark.parametrize("change", [
    {"amount_cents": -1}, {"amount_cents": "1250"}, {"currency": "XXX"},
    {"iban": "<script>"}, {"admin": True},
])
def test_entrada_invalida_se_rechaza(client, change):
    response = client.post("/v1/payments", json={**VALID, **change},
                           headers=auth("alice"))
    assert response.status_code == 400


def test_solo_el_propietario_ve_su_pago(client):
    created = client.post("/v1/payments", json=VALID, headers=auth("alice"))
    assert created.status_code == 201
    url = f"/v1/payments/{created.get_json()['id']}"
    assert client.get(url, headers=auth("alice")).status_code == 200
    assert client.get(url, headers=auth("bob")).status_code == 404


def test_sql_injection_no_devuelve_datos(client):
    client.post("/v1/payments", json=VALID, headers=auth("alice"))
    response = client.get("/v1/payments/x'%20OR%201=1%20--",
                          headers=auth("bob"))
    assert response.status_code == 404
