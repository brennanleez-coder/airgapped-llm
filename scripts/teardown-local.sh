#!/usr/bin/env bash
# Tear down local k3d registry + dev/prod clusters, optional Terraform destroy, remove dev state.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT}"

RUN_DESTROY="${TEARDOWN_TERRAFORM_DESTROY:-1}"

if [[ -f "${ROOT}/scripts/stop-grafana-port-forward.sh" ]]; then
  bash "${ROOT}/scripts/stop-grafana-port-forward.sh" || true
fi
rm -f "${ROOT}/.grafana-port-forward.log"

if [[ "${RUN_DESTROY}" == "1" ]] && command -v terraform >/dev/null 2>&1; then
  if k3d cluster list 2>/dev/null | awk '{print $1}' | grep -qx 'llm-dev'; then
    kubectl config use-context k3d-llm-dev >/dev/null 2>&1 || true
    echo "==> terraform destroy (dev)"
    terraform -chdir="${ROOT}/infra/envs/dev" destroy -auto-approve || true
  else
    echo "==> skip terraform destroy (no llm-dev cluster)"
  fi
fi

echo "==> remove Terraform dev state (fresh apply next time)"
rm -f "${ROOT}/infra/envs/dev/terraform.tfstate" "${ROOT}/infra/envs/dev/terraform.tfstate.backup"

echo "==> delete k3d clusters"
for c in llm-dev llm-prod; do
  if k3d cluster list 2>/dev/null | awk '{print $1}' | grep -qx "${c}"; then
    k3d cluster delete "${c}"
  else
    echo "cluster ${c} not present"
  fi
done

echo "==> delete k3d registry"
if k3d registry list 2>/dev/null | awk '{print $1}' | grep -qx 'k3d-llm-registry'; then
  k3d registry delete k3d-llm-registry
else
  echo "registry k3d-llm-registry not present"
fi

echo "==> remove buildx builder (optional)"
docker buildx rm air-gapped-llm-builder-host 2>/dev/null || true

echo "==> remove images pushed to local registry mirror"
while IFS= read -r img; do
  [[ -z "${img}" ]] && continue
  docker rmi -f "${img}" 2>/dev/null || true
done < <(docker images --format '{{.Repository}}:{{.Tag}}' 2>/dev/null | grep -E '^127\.0\.0\.1:500[01]/' || true)

echo "Done. You can run: make setup-dev"
