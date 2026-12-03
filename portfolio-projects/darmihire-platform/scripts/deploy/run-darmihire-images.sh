#!/usr/bin/env bash

set -euo pipefail

# ============================================================
# DarmiHire - Production Pull & Run
#
# Usage:
#   ./run-darmihire-images.sh v1.0.0
#
# Requires:
#   docker-compose.yml
#   .env
#   nginx/nginx.conf
#   Docker Hub login with pull access to the image repository
#
# Location:
#   /opt/darmihire
# ============================================================

APP_DIR="/opt/darmihire"
REPOSITORY="hafizsikandar/darmisolutions"
PLATFORM="linux/amd64"
BACKEND_READINESS_URL="http://127.0.0.1:8080/actuator/health/readiness"

VERSION="${1:-}"

if [ -z "$VERSION" ]; then
    echo "ERROR: Version is required."
    echo
    echo "Usage:"
    echo "  ./run-darmihire-images.sh v1.0.0"
    exit 1
fi

BACKEND_IMAGE="${REPOSITORY}:darmihire-backend-${VERSION}"
FRONTEND_IMAGE="${REPOSITORY}:darmihire-frontend-${VERSION}"

echo "======================================================"
echo " DarmiHire Production Deployment"
echo "======================================================"
echo
echo "Version: ${VERSION}"
echo
echo "Backend:"
echo "  ${BACKEND_IMAGE}"
echo
echo "Frontend:"
echo "  ${FRONTEND_IMAGE}"
echo
echo "======================================================"

# ------------------------------------------------------------
# Go to production directory
# ------------------------------------------------------------

cd "${APP_DIR}"

# ------------------------------------------------------------
# Validate required files
# ------------------------------------------------------------

echo
echo "[1/6] Checking production configuration..."

if [ ! -f "docker-compose.yml" ]; then
    echo "ERROR: ${APP_DIR}/docker-compose.yml not found."
    exit 1
fi

if [ ! -f ".env" ]; then
    echo "ERROR: ${APP_DIR}/.env not found."
    exit 1
fi

if [ ! -f "nginx/nginx.conf" ]; then
    echo "ERROR: ${APP_DIR}/nginx/nginx.conf not found."
    exit 1
fi

# ------------------------------------------------------------
# Check Docker
# ------------------------------------------------------------

echo
echo "[2/6] Checking Docker..."

if ! command -v docker >/dev/null 2>&1; then
    echo "ERROR: Docker is not installed."
    exit 1
fi

if ! docker info >/dev/null 2>&1; then
    echo "ERROR: Docker daemon is not running."
    exit 1
fi

if ! docker compose version >/dev/null 2>&1; then
    echo "ERROR: Docker Compose plugin is not installed."
    exit 1
fi

# ------------------------------------------------------------
# Export deployment image variables
# ------------------------------------------------------------

export DARMIHIRE_BACKEND_IMAGE="${BACKEND_IMAGE}"
export DARMIHIRE_FRONTEND_IMAGE="${FRONTEND_IMAGE}"
export DARMIHIRE_NGINX_BIND="127.0.0.1:8088"
GATEWAY_URL="http://${DARMIHIRE_NGINX_BIND}"

echo
echo "[3/6] Validating Docker Compose..."

LEGACY_BACKEND_PROBE="curl --fail --silent http://localhost:8080/actuator/health || exit 1"
if grep -Fq -- "${LEGACY_BACKEND_PROBE}" docker-compose.yml; then
    BACKEND_PROBE="curl --noproxy 127.0.0.1 --fail-with-body --silent --show-error ${BACKEND_READINESS_URL} || exit 1"
    sed -i.bak "s@${LEGACY_BACKEND_PROBE}@${BACKEND_PROBE}@" docker-compose.yml
    echo "Updated the backend health check. Backup saved to docker-compose.yml.bak."
fi

if ! docker compose config backend | grep -F -- "${BACKEND_READINESS_URL}" >/dev/null; then
    printf 'ERROR: The backend health check must use %s.\n' "${BACKEND_READINESS_URL}" >&2
    exit 1
fi

# ------------------------------------------------------------
# Pull images FIRST
# ------------------------------------------------------------

echo
echo "[4/6] Pulling production images..."

for image in "${BACKEND_IMAGE}" "${FRONTEND_IMAGE}"; do
    if ! docker pull --platform "${PLATFORM}" "${image}"; then
        printf 'ERROR: Could not pull %s.\n' "${image}" >&2
        printf 'For access denied, run docker login as the same Linux user and use a Docker Hub account with pull access to %s.\n' "${REPOSITORY}" >&2
        printf 'If the tag is missing, publish version %s before deploying it.\n' "${VERSION}" >&2
        exit 1
    fi
done

docker compose pull postgres nginx

# ------------------------------------------------------------
# Start/recreate containers
# ------------------------------------------------------------

echo
echo "[5/6] Starting DarmiHire and waiting for health checks..."

if ! docker compose up -d --no-build --remove-orphans --wait --wait-timeout 150; then
    echo "ERROR: DarmiHire failed to start." >&2
    docker compose ps -a >&2 || true

    BACKEND_CONTAINER="$(docker compose ps --all --quiet backend || true)"
    if [ -n "${BACKEND_CONTAINER}" ]; then
        echo "Backend health-check command and results:" >&2
        docker inspect --format='{{json .Config.Healthcheck.Test}}{{if .State.Health}}{{range .State.Health.Log}}{{printf "\nexit %d: %s" .ExitCode .Output}}{{end}}{{end}}' \
            "${BACKEND_CONTAINER}" >&2 || true

        echo "Direct backend readiness response:" >&2
        docker compose exec -T backend curl --noproxy '*' --silent --show-error \
            --max-time 5 --write-out '\nHTTP %{http_code}\n' \
            "${BACKEND_READINESS_URL}" >&2 || true
    fi

    echo "Recent PostgreSQL, frontend, and gateway logs:" >&2
    docker compose logs --tail=30 postgres frontend nginx >&2 || true
    echo "Recent backend logs:" >&2
    docker compose logs --tail=100 backend >&2 || true
    exit 1
fi

# ------------------------------------------------------------
# Verify local gateway
# ------------------------------------------------------------

echo
echo "[6/6] Testing production gateway..."

if ! curl \
    --fail \
    --silent \
    --show-error \
    --max-time 10 \
    "${GATEWAY_URL}/health"; then

    echo
    echo
    echo "ERROR: DarmiHire gateway health check failed."
    exit 1
fi

echo
echo
echo "======================================================"
echo " DarmiHire deployed successfully"
echo "======================================================"
echo
echo "Version:"
echo "  ${VERSION}"
echo
echo "Backend:"
echo "  ${BACKEND_IMAGE}"
echo
echo "Frontend:"
echo "  ${FRONTEND_IMAGE}"
echo
echo "Local gateway:"
echo "  ${GATEWAY_URL}"
echo
echo "Production:"
echo "  http://darmihire.darmisolutions.com"
echo
echo "======================================================"

docker compose ps
