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
#
# Location:
#   /opt/darmihire
# ============================================================

APP_DIR="/opt/darmihire"
REPOSITORY="hafizsikandar/darmisolutions"
PLATFORM="linux/amd64"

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
echo "[1/7] Checking production configuration..."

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
echo "[2/7] Checking Docker..."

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

echo
echo "[3/7] Validating Docker Compose..."

docker compose config >/dev/null

# ------------------------------------------------------------
# Pull images FIRST
# ------------------------------------------------------------

echo
echo "[4/7] Pulling production images..."

docker pull --platform "${PLATFORM}" "${BACKEND_IMAGE}"
docker pull --platform "${PLATFORM}" "${FRONTEND_IMAGE}"

docker compose pull postgres nginx

# ------------------------------------------------------------
# Start/recreate containers
# ------------------------------------------------------------

echo
echo "[5/7] Starting DarmiHire..."

docker compose up -d --remove-orphans

# ------------------------------------------------------------
# Wait for health checks
# ------------------------------------------------------------

echo
echo "[6/7] Waiting for containers..."

MAX_ATTEMPTS=30
ATTEMPT=1

while [ "$ATTEMPT" -le "$MAX_ATTEMPTS" ]; do

    POSTGRES_STATUS="$(docker inspect \
        --format='{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' \
        darmihire-postgres 2>/dev/null || echo "missing")"

    BACKEND_STATUS="$(docker inspect \
        --format='{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' \
        darmihire-backend 2>/dev/null || echo "missing")"

    FRONTEND_STATUS="$(docker inspect \
        --format='{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' \
        darmihire-frontend 2>/dev/null || echo "missing")"

    NGINX_STATUS="$(docker inspect \
        --format='{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' \
        darmihire-nginx 2>/dev/null || echo "missing")"

    echo
    echo "Attempt ${ATTEMPT}/${MAX_ATTEMPTS}"
    echo "  PostgreSQL: ${POSTGRES_STATUS}"
    echo "  Backend:    ${BACKEND_STATUS}"
    echo "  Frontend:   ${FRONTEND_STATUS}"
    echo "  Nginx:      ${NGINX_STATUS}"

    if [ "$POSTGRES_STATUS" = "healthy" ] \
        && [ "$BACKEND_STATUS" = "healthy" ] \
        && [ "$FRONTEND_STATUS" = "healthy" ] \
        && [ "$NGINX_STATUS" = "healthy" ]; then

        echo
        echo "All containers are healthy."
        break
    fi

    if [ "$ATTEMPT" -eq "$MAX_ATTEMPTS" ]; then
        echo
        echo "ERROR: Containers did not become healthy."
        echo
        echo "Container status:"
        docker compose ps

        echo
        echo "Backend logs:"
        docker compose logs backend --tail=100

        exit 1
    fi

    ATTEMPT=$((ATTEMPT + 1))

    sleep 5
done

# ------------------------------------------------------------
# Verify local gateway
# ------------------------------------------------------------

echo
echo "[7/7] Testing production gateway..."

if ! curl \
    --fail \
    --silent \
    --show-error \
    --max-time 10 \
    http://127.0.0.1:8088/health; then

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
echo "  http://127.0.0.1:8088"
echo
echo "Production:"
echo "  http://darmihire.darmisolutions.com"
echo
echo "======================================================"

docker compose ps