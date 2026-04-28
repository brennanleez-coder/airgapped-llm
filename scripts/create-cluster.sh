#!/usr/bin/env bash
set -euo pipefail

ENVIRONMENT="${1:-dev}"
REGISTRY_NAME="${REGISTRY_NAME:-llm-registry}"
K3S_IMAGE="${K3S_IMAGE:-rancher/k3s:v1.31.5-k3s1}"
K3S_STALE_IMAGE="${K3S_STALE_IMAGE:-rancher/k3s:v1.31.5-k3s1-amd64-local}"
CLUSTER_NAME="llm-${ENVIRONMENT}"

case "$(uname -m)" in
  arm64|aarch64)
    K3S_PLATFORM="${K3S_PLATFORM:-linux/arm64}"
    ;;
  x86_64|amd64)
    K3S_PLATFORM="${K3S_PLATFORM:-linux/amd64}"
    ;;
  *)
    K3S_PLATFORM="${K3S_PLATFORM:-}"
    ;;
esac

case "${ENVIRONMENT}" in
  dev)
    AGENTS="${AGENTS:-1}"
    API_PORT="${API_PORT:-8080}"
    # Stable Kubernetes API on loopback — avoids flaky TLS/watch issues from https://0.0.0.0:<random-port>
    DEFAULT_K3D_API_PORT="127.0.0.1:6550@6443"
    ;;
  prod)
    AGENTS="${AGENTS:-2}"
    API_PORT="${API_PORT:-8081}"
    DEFAULT_K3D_API_PORT="127.0.0.1:6551@6443"
    ;;
  *)
    echo "Usage: $0 dev|prod" >&2
    exit 1
    ;;
esac

K3D_API_PORT="${K3D_API_PORT:-${DEFAULT_K3D_API_PORT}}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if k3d cluster list | awk '{print $1}' | grep -qx "${CLUSTER_NAME}"; then
  echo "Cluster ${CLUSTER_NAME} already exists"
else
  docker image rm "${K3S_STALE_IMAGE}" "${K3S_IMAGE}" >/dev/null 2>&1 || true
  if [[ -n "${K3S_PLATFORM}" ]]; then
    docker pull --platform "${K3S_PLATFORM}" "${K3S_IMAGE}"
  else
    docker pull "${K3S_IMAGE}"
  fi

  k3d cluster create "${CLUSTER_NAME}" \
    --api-port "${K3D_API_PORT}" \
    --registry-use "k3d-${REGISTRY_NAME}:5000" \
    --image "${K3S_IMAGE}" \
    --agents "${AGENTS}" \
    -p "${API_PORT}:80@loadbalancer"
fi

kubectl config use-context "k3d-${CLUSTER_NAME}"
bash "${SCRIPT_DIR}/fix-k3d-kubeconfig-api.sh" "k3d-${CLUSTER_NAME}"
kubectl get nodes
