# PagosPec3 Payments: laboratorio de Security Gates (PEC3)

Empresa ficticia. Sin datos reales. La infraestructura se analiza, no se despliega.

## Reproducir
Requisitos: Linux x86-64, Docker, Git y conexion a Internet.

    git config core.hooksPath .githooks
    for g in secrets sast sca iac policy test build image dast; do ./gates.sh $g || break; done

## Contenido
- `.github/workflows/security.yml`: pipeline con los Security Gates
- `gates.sh`: controles, iguales en local y en CI
- `policy/deployment.rego`: politica como codigo
- `infra/`, `deploy/`: infraestructura y despliegue analizados
- `app/`, `tests/`: API de pagos y pruebas de abuso
