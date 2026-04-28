#!/usr/bin/env bash
# After a successful local setup (builds + terraform init on the dev env), pack everything
# needed to copy to an air-gapped machine into dist/airgap-bundle-<stamp>/.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"
OUT="${OUT:-${ROOT}/dist/airgap-bundle-${STAMP}}"
WORKDIR="${OUT}/air-gapped-llm"

REGISTRY="${REGISTRY:-127.0.0.1:5001}"
TAG="${TAG:-0.1.0}"
INFERENCE_IMAGE="${REGISTRY}/vllm-dev:${TAG}"
AGENT_IMAGE="${REGISTRY}/diagnostic-agent-dev:${TAG}"

die() {
  echo "error: $*" >&2
  exit 1
}

command -v rsync >/dev/null 2>&1 || die "rsync is required"
command -v terraform >/dev/null 2>&1 || die "terraform is required"

# Multi-arch buildx pushes often do not leave tags in the local engine; pull from the registry before docker save.
ensure_local_image() {
  local img="$1"
  if docker image inspect "${img}" >/dev/null 2>&1; then
    return 0
  fi
  echo "==> pulling ${img} (not present locally after buildx --push)"
  docker pull "${img}"
}

for img in "${INFERENCE_IMAGE}" "${AGENT_IMAGE}"; do
  ensure_local_image "${img}" || die "could not load ${img} — ensure registry is running (make registry), images were pushed (make build-dev / build-agent-dev), then retry"
done

shopt -s nullglob
_vendor=( "${ROOT}/vendor"/kube-prometheus-stack-*.tgz )
shopt -u nullglob
[[ ${#_vendor[@]} -gt 0 ]] || die "missing vendored Helm charts — run: ./scripts/fetch-offline-charts.sh"

mkdir -p "${WORKDIR}"

echo "==> copy repo tree into ${WORKDIR}"
rsync -a \
  --exclude '.git/' \
  --exclude '.terraform/' \
  --exclude '*.tfstate' \
  --exclude '*.tfstate.backup' \
  --exclude 'dist/' \
  --exclude '.DS_Store' \
  --exclude '.cursor/' \
  --exclude '.chart-inspect-kps/' \
  "${ROOT}/" "${WORKDIR}/"

echo "==> terraform providers mirror (offline install)"
terraform -chdir="${ROOT}/infra/envs/dev" init -upgrade >/dev/null
terraform -chdir="${ROOT}/infra/envs/dev" providers mirror \
  -platform=darwin_arm64 \
  -platform=linux_amd64 \
  -platform=linux_arm64 \
  "${WORKDIR}/terraform-provider-mirror"

# Relative paths break terraform init -chdir=infra/envs/dev (cwd is not repo root).
cat >"${WORKDIR}/terraform-airgap.tfrc" <<EOF
# Absolute mirror path for offline init with \`-chdir=infra/envs/dev\`.
provider_installation {
  filesystem_mirror {
    path    = "${WORKDIR}/terraform-provider-mirror"
    include = ["registry.terraform.io/hashicorp/*"]
  }
  direct {
    exclude = ["registry.terraform.io/hashicorp/*"]
  }
}
EOF

echo "==> export Docker images"
"${ROOT}/scripts/export-images.sh" "${OUT}/images.tar" "${INFERENCE_IMAGE}" "${AGENT_IMAGE}"

TFVARS_SRC="${ROOT}/infra/envs/dev/terraform.tfvars"
if [[ -f "${TFVARS_SRC}" ]]; then
  cp "${TFVARS_SRC}" "${OUT}/bundled-terraform.tfvars.snapshot"
fi

cat > "${OUT}/README-OFFLINE.txt" <<EOF
Air-gap transfer bundle generated at ${STAMP}

Contents:
  air-gapped-llm/          Complete project tree (no .git / terraform state)
  air-gapped-llm/terraform-provider-mirror   Hashicorp providers for offline terraform init
  air-gapped-llm/terraform-airgap.tfrc        Points Terraform at the mirror above
  images.tar / images.tar.sha256              Inference + diagnostic-agent images (${TAG})
  bundled-terraform.tfvars.snapshot           Copy of dev terraform.tfvars at package time (optional reference)

On the disconnected machine (same paths as above; inference images live next to this folder):

  Automated path — from inside air-gapped-llm/:

       make offline-setup

  (same as \`make airgap-bootstrap\`) — verifies images.tar checksum unless SKIP_IMAGE_CHECKSUM=1, docker load,
  starts the local registry, pushes both app images, runs configure-dev-agent, creates k3d llm-dev,
  terraform init with terraform-airgap.tfrc, and terraform apply -auto-approve.

  Image-only (no cluster / terraform):

       SKIP_CLUSTER=1 make offline-setup

  Manual path (custom registry host, etc.): load images.tar, push to your registry, edit terraform.tfvars,
  export TF_CLI_CONFIG_FILE=\$PWD/terraform-airgap.tfrc, terraform init / apply under infra/envs/dev.

Notes:
  - k3d still needs rancher/k3s and any base images — preload or online pull once before full offline use.
  - Helm charts for Prometheus/Grafana/Loki pull many container images at apply time; mirror those separately for a strictly offline cluster.
EOF

echo ""
echo "Bundle ready: ${OUT}"
echo "Size (approx):"
du -sh "${OUT}"
