#!/usr/bin/env bash
# One-shot prod-like bootstrap on k3d: registry → llm-prod cluster → charts → images → tfvars → terraform.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT}"

echo "==> registry"
make registry

echo "==> cluster (llm-prod)"
make cluster-prod

echo "==> vendored Helm charts"
./scripts/fetch-offline-charts.sh

echo "==> build inference + agent images"
make build-prod
make build-agent-prod

echo "==> terraform.tfvars (digest-pinned)"
make configure-prod-agent

echo "==> terraform apply"
terraform -chdir=infra/envs/prod init -upgrade
terraform -chdir=infra/envs/prod apply -auto-approve

echo "Done. Prod ingress uses port 8081 (see README). Optional: make grafana"
