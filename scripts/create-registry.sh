#!/usr/bin/env bash
set -euo pipefail

REGISTRY_NAME="${REGISTRY_NAME:-llm-registry}"
REGISTRY_HOST_PORT="${REGISTRY_HOST_PORT:-5001}"

if k3d registry list | awk '{print $1}' | grep -qx "k3d-${REGISTRY_NAME}"; then
  echo "Registry k3d-${REGISTRY_NAME} already exists"
else
  k3d registry create "${REGISTRY_NAME}" --port "${REGISTRY_HOST_PORT}"
fi

echo "Local push endpoint: localhost:${REGISTRY_HOST_PORT}"
echo "In-cluster endpoint: k3d-${REGISTRY_NAME}:5000"
