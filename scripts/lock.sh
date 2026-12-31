#!/usr/bin/env bash
# Resuelve requirements.in y fija version y hash de cada dependencia.
set -euo pipefail
cd "$(dirname "$0")/.."
docker run --rm -v "$PWD:/w" -w /w python:3.13-slim sh -c \
  "pip install -q pip-tools && pip-compile -q --generate-hashes --strip-extras -o requirements.txt requirements.in && chown $(id -u):$(id -g) requirements.txt"
