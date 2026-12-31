"""Uso: make_token.py USUARIO. Solo para pruebas de laboratorio."""
import os
import sys
import time

import jwt

print(jwt.encode(
    {
        "sub": sys.argv[1],
        "aud": "pagospec3-payments",
        "scope": "payments:read payments:write",
        "exp": int(time.time()) + 3600,
    },
    os.environ["JWT_SECRET"],
    algorithm="HS256",
))
