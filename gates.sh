#!/usr/bin/env bash
# Security Gates. Uso: ./gates.sh commit|secrets|sast|sca|iac|policy|test|build|image|dast
set -euo pipefail
cd "$(dirname "$0")"

GITLEAKS=ghcr.io/gitleaks/gitleaks:v8.30.1
SEMGREP=semgrep/semgrep:1.190.0
GRYPE=anchore/grype:v0.124.0
SYFT=anchore/syft:v1.58.0
CHECKOV=bridgecrew/checkov:3.4.18
CONFTEST=openpolicyagent/conftest:v0.71.1
ZAP=ghcr.io/zaproxy/zaproxy:stable
PYTHON=python:3.13-slim
IMAGE="${IMAGE:-pagospec3-payments:dev}"
mkdir -p reports

case "${1:-}" in
  commit)   # Solo lo que se va a confirmar: rapido
    docker run --rm -v "$PWD:/repo:ro" "$GITLEAKS" git /repo --pre-commit --staged \
      --config /repo/.gitleaks.toml --redact --verbose ;;
  secrets)  # Todo el historial de la rama
    docker run --rm -v "$PWD:/repo:ro" "$GITLEAKS" git /repo --log-opts=HEAD \
      --config /repo/.gitleaks.toml --redact --verbose ;;
  sast)
    docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD:/src" -w /src "$SEMGREP" \
      semgrep scan --metrics=off --config p/python --config .semgrep/ \
      --severity ERROR --error app/ ;;
  sca)      # Bloquea High o Critical que ya tengan correccion
    docker run --rm -v "$PWD:/src:ro" "$GRYPE" dir:/src --exclude './reports/**' \
      --only-fixed --fail-on high ;;
  iac)
    docker run --rm -v "$PWD:/code:ro" "$CHECKOV" -d /code \
      --framework terraform dockerfile --compact \
      --check CKV_AWS_24,CKV_AWS_53,CKV_AWS_54,CKV_AWS_55,CKV_AWS_56,CKV_DOCKER_3 ;;
  policy)
    docker run --rm -v "$PWD:/project:ro" -w /project "$CONFTEST" \
      test deploy/deployment.yaml --policy policy ;;
  test)
    docker run --rm -v "$PWD:/w:ro" -w /w -e PYTHONDONTWRITEBYTECODE=1 "$PYTHON" sh -c \
      "pip install -q --root-user-action=ignore --require-hashes -r requirements.txt &&
       pip install -q --root-user-action=ignore pytest &&
       python -m pytest -v -p no:cacheprovider" ;;
  build)
    docker build -t "$IMAGE" . ;;
  image)    # SBOM de la imagen y analisis de ese SBOM
    docker save "$IMAGE" -o reports/image.tar
    docker run --rm -v "$PWD/reports:/r" "$SYFT" docker-archive:/r/image.tar \
      -o cyclonedx-json > reports/sbom.cdx.json
    rm -f reports/image.tar
    docker run --rm -v "$PWD/reports:/r:ro" "$GRYPE" sbom:/r/sbom.cdx.json \
      --only-fixed --fail-on critical ;;
  dast)
    export JWT_SECRET="$(openssl rand -hex 32)"
    trap 'docker rm -f pagospec3-dast >/dev/null 2>&1; docker network rm pagospec3-net >/dev/null 2>&1 || true' EXIT
    docker network create pagospec3-net >/dev/null
    docker run -d --name pagospec3-dast --network pagospec3-net -e JWT_SECRET \
      -p 127.0.0.1:18080:8080 "$IMAGE" >/dev/null
    for _ in $(seq 1 30); do
      curl -fsS http://127.0.0.1:18080/health >/dev/null 2>&1 && break; sleep 1
    done
    curl -fsS http://127.0.0.1:18080/health
    TOKEN="$(docker run --rm -e JWT_SECRET -v "$PWD/scripts:/s:ro" \
      --entrypoint python "$IMAGE" /s/make_token.py zap)"
    chmod a+rwx dast
    docker run --rm --network pagospec3-net -e ZAP_AUTH_HEADER_VALUE="Bearer $TOKEN" \
      -v "$PWD/dast:/zap/wrk:rw" "$ZAP" zap-api-scan.py -t openapi.yaml -f openapi \
      -c rules.tsv -I -r zap-report.html ;;
  *) echo "Uso: ./gates.sh commit|secrets|sast|sca|iac|policy|test|build|image|dast"; exit 2 ;;
esac
