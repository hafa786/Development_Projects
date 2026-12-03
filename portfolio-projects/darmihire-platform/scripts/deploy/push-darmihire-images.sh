#!/usr/bin/env bash

set -euo pipefail

# ============================================================
# DarmiHire - Build & Push Production Docker Images
#
# Usage:
#   ./push-darmihire-images.sh v1.0.0
#
# Images:
#   hafizsikandar/darmisolutions:darmihire-backend-v1.0.0
#   hafizsikandar/darmisolutions:darmihire-frontend-v1.0.0
#
# Also updates:
#   hafizsikandar/darmisolutions:darmihire-backend-latest
#   hafizsikandar/darmisolutions:darmihire-frontend-latest
# ============================================================

REPOSITORY="hafizsikandar/darmisolutions"
PLATFORM="linux/amd64"
VERSION="${1:-}"

if [ -z "$VERSION" ]; then
    echo "ERROR: Version is required."
    echo
    echo "Usage:"
    echo "  ./push-darmihire-images.sh v1.0.0"
    exit 1
fi

BACKEND_VERSION="${REPOSITORY}:darmihire-backend-${VERSION}"
BACKEND_LATEST="${REPOSITORY}:darmihire-backend-latest"

FRONTEND_VERSION="${REPOSITORY}:darmihire-frontend-${VERSION}"
FRONTEND_LATEST="${REPOSITORY}:darmihire-frontend-latest"

echo "======================================================"
echo " DarmiHire Docker Image Build & Push"
echo "======================================================"
echo
echo "Version:    ${VERSION}"
echo "Repository: ${REPOSITORY}"
echo "Platform:   ${PLATFORM}"
echo
echo "Backend:"
echo "  ${BACKEND_VERSION}"
echo
echo "Frontend:"
echo "  ${FRONTEND_VERSION}"
echo "======================================================"

# ------------------------------------------------------------
# Check required files
# ------------------------------------------------------------

if [ ! -f "backend/Dockerfile" ]; then
    echo "ERROR: backend/Dockerfile not found."
    echo "Run this script from the DarmiHire project root."
    exit 1
fi

if [ ! -f "frontend/Dockerfile" ]; then
    echo "ERROR: frontend/Dockerfile not found."
    echo "Run this script from the DarmiHire project root."
    exit 1
fi

# ------------------------------------------------------------
# Check Docker
# ------------------------------------------------------------

if ! command -v docker >/dev/null 2>&1; then
    echo "ERROR: Docker is not installed."
    exit 1
fi

if ! docker info >/dev/null 2>&1; then
    echo "ERROR: Docker daemon is not running."
    exit 1
fi

echo
echo "[1/5] Checking Docker Hub login..."

if ! docker info 2>/dev/null | grep -q "Username:"; then
    echo "Docker Hub login may be required."
    docker login
fi

# ------------------------------------------------------------
# Build backend and push images
# ------------------------------------------------------------

echo
echo "[2/4] Building and pushing backend..."

docker buildx build \
    --platform "${PLATFORM}" \
    -t "${BACKEND_VERSION}" \
    -t "${BACKEND_LATEST}" \
    --push \
    ./backend

echo
echo "[3/4] Building and pushing frontend..."

docker buildx build \
    --platform "${PLATFORM}" \
    -t "${FRONTEND_VERSION}" \
    -t "${FRONTEND_LATEST}" \
    --push \
    ./frontend

echo
echo "[4/4] Images successfully pushed for ${PLATFORM}."

# # ------------------------------------------------------------
# # Push versioned images
# # ------------------------------------------------------------

# echo
# echo "[4/5] Pushing versioned images..."

# docker push "${BACKEND_VERSION}"
# docker push "${FRONTEND_VERSION}"

# # ------------------------------------------------------------
# # Push latest aliases
# # ------------------------------------------------------------

# echo
# echo "[5/5] Updating latest images..."

# docker push "${BACKEND_LATEST}"
# docker push "${FRONTEND_LATEST}"

echo
echo "======================================================"
echo " DarmiHire images pushed successfully"
echo "======================================================"
echo
echo "Production version:"
echo
echo "  ${BACKEND_VERSION}"
echo "  ${FRONTEND_VERSION}"
echo
echo "Latest aliases:"
echo
echo "  ${BACKEND_LATEST}"
echo "  ${FRONTEND_LATEST}"
echo
echo "Deploy on VPS with:"
echo
echo "  ./run-darmihire-images.sh ${VERSION}"
echo "======================================================"
