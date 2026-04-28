#!/usr/bin/env bash
# Run inside an unpacked bundle: .../dist/airgap-bundle-*/air-gapped-llm/
# Loads images.tar from the bundle root, starts the local registry, pushes tags,
# writes terraform.tfvars with fresh digests, creates k3d dev cluster, terraform apply.
#
# Requires on the air-gapped host: Docker, k3d, kubectl, Helm, Terraform (same as dev setup).
# Monitoring Helm charts still pull many container images at apply time — preload/mirror those
# separately if the cluster has no outbound registry access (see README).

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT}"

if [[ "$(basename "${ROOT}")" == "air-gapped-llm" ]]; then
  BUNDLE_ROOT_DEFAULT="$(cd "${ROOT}/.." && pwd)"
else
  BUNDLE_ROOT_DEFAULT="${ROOT}"
fi
BUNDLE_ROOT="${BUNDLE_ROOT:-${BUNDLE_ROOT_DEFAULT}}"

SKIP_IMAGE_CHECKSUM="${SKIP_IMAGE_CHECKSUM:-0}"
SKIP_CLUSTER="${SKIP_CLUSTER:-0}"

REGISTRY="${REGISTRY:-127.0.0.1:5001}"
TAG="${TAG:-0.1.0}"

IMAGES_TAR="${BUNDLE_ROOT}/images.tar"
SHA_FILE="${BUNDLE_ROOT}/images.tar.sha256"

die() {
  echo "error: $*" >&2
  exit 1
}

# Terraform resolves filesystem_mirror paths vs cwd when using -chdir; use absolute mirror path.
write_terraform_airgap_tfrc() {
  local root="$1"
  [[ -d "${root}/terraform-provider-mirror" ]] ||
    die "missing ${root}/terraform-provider-mirror — incomplete bundle (re-run package-airgap-bundle or restore mirror)"
  cat >"${root}/terraform-airgap.tfrc" <<EOF
# Generated — absolute mirror path so \`terraform -chdir=infra/envs/dev init\` finds plugins.
provider_installation {
  filesystem_mirror {
    path    = "${root}/terraform-provider-mirror"
    include = ["registry.terraform.io/hashicorp/*"]
  }
  direct {
    exclude = ["registry.terraform.io/hashicorp/*"]
  }
}
EOF
}

[[ -f "${IMAGES_TAR}" ]] || die "missing ${IMAGES_TAR} — expected path/to/airgap-bundle-*/images.tar beside this repo copy"

for bin in docker kubectl helm terraform k3d; do
  command -v "${bin}" >/dev/null 2>&1 || die "missing '${bin}' on PATH"
done

if [[ "${SKIP_IMAGE_CHECKSUM}" != "1" ]] && [[ -f "${SHA_FILE}" ]]; then
  echo "==> verify images.tar checksum"
  (cd "${BUNDLE_ROOT}" && shasum -a 256 -c "$(basename "${SHA_FILE}")")
elif [[ ! -f "${SHA_FILE}" ]]; then
  echo "warn: no ${SHA_FILE}; skipping checksum (set SKIP_IMAGE_CHECKSUM=1 to silence)"
fi

echo "==> docker load"
docker load -i "${IMAGES_TAR}"

echo "==> local registry"
make registry

echo "==> push images to ${REGISTRY}"
docker push "${REGISTRY}/vllm-dev:${TAG}"
docker push "${REGISTRY}/diagnostic-agent-dev:${TAG}"

echo "==> terraform.tfvars with digest pins"
REGISTRY="${REGISTRY}" make configure-dev-agent

vendor_missing=0
shopt -s nullglob
_v=( vendor/kube-prometheus-stack-*.tgz )
shopt -u nullglob
[[ ${#_v[@]} -eq 0 ]] && vendor_missing=1

if [[ "${vendor_missing}" -eq 1 ]]; then
  echo "==> fetch Helm charts into vendor/"
  ./scripts/fetch-offline-charts.sh
else
  echo "==> vendor/ Helm charts already present; skipping fetch-offline-charts.sh"
fi

echo "==> terraform-airgap.tfrc (absolute path to provider mirror)"
write_terraform_airgap_tfrc "${ROOT}"
export TF_CLI_CONFIG_FILE="${ROOT}/terraform-airgap.tfrc"

if [[ "${SKIP_CLUSTER}" == "1" ]]; then
  echo "SKIP_CLUSTER=1 — stopping before k3d cluster + terraform apply"
  echo "When ready: terraform -chdir=infra/envs/dev init -upgrade && terraform -chdir=infra/envs/dev apply"
  exit 0
fi

echo "==> k3d cluster llm-dev"
make cluster-dev

echo "==> terraform init (offline mirror)"
terraform -chdir="${ROOT}/infra/envs/dev" init -upgrade

echo "==> import existing namespaces / Helm releases into state (if cluster reused / partial apply)"
"${ROOT}/scripts/terraform-import-cluster-state.sh"

echo "==> terraform apply"
terraform -chdir="${ROOT}/infra/envs/dev" apply -auto-approve

echo ""
echo "Done. Optional: make grafana"
echo "Monitor/chart container images must be reachable by the cluster or pre-imported into your registry — offline applies often fail until those images exist."
