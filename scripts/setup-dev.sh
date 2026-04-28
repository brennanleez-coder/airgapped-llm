#!/usr/bin/env bash
# One-shot local dev bootstrap: registry → cluster → charts → images → tfvars → terraform.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT}"

echo "==> registry"
make registry

echo "==> cluster (llm-dev)"
make cluster-dev

echo "==> vendored Helm charts"
./scripts/fetch-offline-charts.sh

echo "==> build inference + agent images"
make build-dev
make build-agent-dev

echo "==> terraform.tfvars (digest-pinned)"
make configure-dev-agent

echo "==> terraform apply"
terraform -chdir=infra/envs/dev init -upgrade
terraform -chdir=infra/envs/dev apply -auto-approve

echo "Done. Optional: make grafana  # then open http://localhost:3000"
