#!/usr/bin/env bash
# k3d often writes kubeconfig with server https://0.0.0.0:<port> — on macOS + Docker Desktop
# that breaks kubectl/Terraform with TLS handshake timeouts and dropped watch streams.
# Rewrite to https://127.0.0.1:<port> for the given context's cluster entry.
#
# Usage: bash scripts/fix-k3d-kubeconfig-api.sh [context]
# Default context: k3d-llm-dev

set -euo pipefail

CONTEXT="${1:-k3d-llm-dev}"

command -v kubectl >/dev/null 2>&1 || {
  echo "error: kubectl required" >&2
  exit 1
}

if ! kubectl config get-contexts -o name 2>/dev/null | grep -qx "${CONTEXT}"; then
  echo "warn: kubeconfig context '${CONTEXT}' not found — skip API URL patch" >&2
  exit 0
fi

cluster="$(kubectl config view --context "${CONTEXT}" --minify -o jsonpath='{.contexts[0].context.cluster}' 2>/dev/null)" || exit 0
[[ -n "${cluster}" ]] || exit 0

server="$(kubectl config view --raw -o jsonpath="{.clusters[?(@.name==\"${cluster}\")].cluster.server}" 2>/dev/null)" || exit 0
[[ -n "${server}" ]] || exit 0

case "${server}" in
  https://0.0.0.0:*)
    new_server="https://127.0.0.1:${server#https://0.0.0.0:}"
    echo "==> kubeconfig: ${cluster} server ${server} -> ${new_server}"
    kubectl config set-cluster "${cluster}" --server="${new_server}" >/dev/null
    ;;
  *)
    # Already localhost / loopback — nothing to do
    ;;
esac
