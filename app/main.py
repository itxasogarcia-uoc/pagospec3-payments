"""API de pagos de laboratorio de PagosPec3 (empresa ficticia)."""
import os
import re

import jwt
from flask import Flask, abort, jsonify, request
from werkzeug.exceptions import HTTPException

from app import repository

IBAN_RE = re.compile(r"[A-Z]{2}[0-9]{2}[A-Z0-9]{11,30}")
CURRENCIES = {"EUR", "USD", "GBP"}
MAX_AMOUNT_CENTS = 1_000_000
FIELDS = {"amount_cents", "currency", "iban"}


def valid_payment(body):
    """Lista blanca: solo se acepta lo que se espera; el resto se rechaza."""
    if not isinstance(body, dict) or set(body) != FIELDS:
        return False
    amount = body["amount_cents"]
    if type(amount) is not int or not 0 < amount <= MAX_AMOUNT_CENTS:
        return False
    if not isinstance(body["currency"], str) or body["currency"] not in CURRENCIES:
        return False
    return isinstance(body["iban"], str) and bool(IBAN_RE.fullmatch(body["iban"]))


def create_app():
    secret = os.environ.get("JWT_SECRET", "")
    if len(secret) < 32:
        raise RuntimeError("JWT_SECRET debe tener al menos 32 caracteres")

    app = Flask(__name__)
    app.config["MAX_CONTENT_LENGTH"] = 4096
    repository.init_db()

    def authenticate(required_scope):
        header = request.headers.get("Authorization", "")
        if not header.startswith("Bearer "):
            abort(401)
        try:
            claims = jwt.decode(
                header[7:],
                secret,
                algorithms=["HS256"],
                audience="pagospec3-payments",
                options={"require": ["exp", "sub", "aud"]},
            )
        except jwt.PyJWTError:
            abort(401)
        if required_scope not in str(claims.get("scope", "")).split():
            abort(403)
        return claims["sub"]

    @app.get("/health")
    def health():
        return jsonify(status="ok")

    @app.post("/v1/payments")
    def create_payment():
        owner = authenticate("payments:write")
        body = request.get_json(silent=True)
        if not valid_payment(body):
            abort(400)
        payment_id = repository.create(owner, **body)
        app.logger.warning("AUDIT payment_created id=%s", payment_id)
        return jsonify(id=payment_id, status="pending"), 201

    @app.get("/v1/payments/<payment_id>")
    def get_payment(payment_id):
        owner = authenticate("payments:read")
        payment = repository.find(payment_id, owner)
        if payment is None:
            abort(404)
        return jsonify(payment)

    @app.errorhandler(HTTPException)
    def http_error(error):
        return jsonify(error=error.name), error.code

    @app.errorhandler(Exception)
    def unexpected_error(error):
        app.logger.error("Error no controlado: %s", type(error).__name__)
        return jsonify(error="Internal Server Error"), 500

    @app.after_request
    def security_headers(response):
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["Cache-Control"] = "no-store"
        return response

    return app
