#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 3 || $# -gt 4 ]]; then
  echo "Usage: $0 <env> <image-name> <model-served-name> [diagnostic-agent-image-name]" >&2
  echo "Example: $0 dev vllm-dev qwen2.5-0.5b-instruct diagnostic-agent-dev" >&2
  exit 1
fi

ENVIRONMENT="$1"
IMAGE_NAME="$2"
MODEL_SERVED_NAME="$3"
AGENT_IMAGE_NAME="${4:-}"

REGISTRY="${REGISTRY:-127.0.0.1:5001}"
IN_CLUSTER_REGISTRY="${IN_CLUSTER_REGISTRY:-k3d-llm-registry:5000}"
TAG="${TAG:-0.1.0}"
TFVARS_PATH="infra/envs/${ENVIRONMENT}/terraform.tfvars"
SOURCE_IMAGE="${REGISTRY}/${IMAGE_NAME}:${TAG}"

case "${ENVIRONMENT}" in
  dev)
    REPLICA_COUNT="${REPLICA_COUNT:-1}"
    CPU_REQUEST="${CPU_REQUEST:-1}"
    CPU_LIMIT="${CPU_LIMIT:-2}"
    MEMORY_REQUEST="${MEMORY_REQUEST:-4Gi}"
    MEMORY_LIMIT="${MEMORY_LIMIT:-6Gi}"
    INGRESS_HOST="${INGRESS_HOST:-llm-dev.localhost}"
    HPA_MIN_REPLICAS="${HPA_MIN_REPLICAS:-1}"
    HPA_MAX_REPLICAS="${HPA_MAX_REPLICAS:-8}"
    HPA_REQUESTS_PER_SECOND_TARGET="${HPA_REQUESTS_PER_SECOND_TARGET:-3}"
    ;;
  prod)
    REPLICA_COUNT="${REPLICA_COUNT:-2}"
    CPU_REQUEST="${CPU_REQUEST:-2}"
    CPU_LIMIT="${CPU_LIMIT:-4}"
    MEMORY_REQUEST="${MEMORY_REQUEST:-6Gi}"
    MEMORY_LIMIT="${MEMORY_LIMIT:-10Gi}"
    INGRESS_HOST="${INGRESS_HOST:-llm-prod.localhost}"
    HPA_MIN_REPLICAS="${HPA_MIN_REPLICAS:-2}"
    HPA_MAX_REPLICAS="${HPA_MAX_REPLICAS:-5}"
    HPA_REQUESTS_PER_SECOND_TARGET="${HPA_REQUESTS_PER_SECOND_TARGET:-10}"
    ;;
  *)
    echo "Unsupported environment: ${ENVIRONMENT}" >&2
    exit 1
    ;;
esac

DIGEST="$(./scripts/resolve-digest.sh "${SOURCE_IMAGE}")"

AGENT_DIGEST=""
if [[ -n "${AGENT_IMAGE_NAME}" ]]; then
  AGENT_DIGEST="$(./scripts/resolve-digest.sh "${REGISTRY}/${AGENT_IMAGE_NAME}:${TAG}")"
fi

cat > "${TFVARS_PATH}" <<EOF
image_repository  = "${IN_CLUSTER_REGISTRY}/${IMAGE_NAME}"
image_digest      = "${DIGEST}"
model_served_name = "${MODEL_SERVED_NAME}"
replica_count     = ${REPLICA_COUNT}
cpu_request       = "${CPU_REQUEST}"
cpu_limit         = "${CPU_LIMIT}"
memory_request    = "${MEMORY_REQUEST}"
memory_limit      = "${MEMORY_LIMIT}"
ingress_host      = "${INGRESS_HOST}"
hpa_enabled       = true
hpa_min_replicas  = ${HPA_MIN_REPLICAS}
hpa_max_replicas  = ${HPA_MAX_REPLICAS}
hpa_requests_per_second_target = "${HPA_REQUESTS_PER_SECOND_TARGET}"
EOF

if [[ -n "${AGENT_IMAGE_NAME}" ]]; then
  cat >> "${TFVARS_PATH}" <<EOF
diagnostic_agent_image_repository = "${IN_CLUSTER_REGISTRY}/${AGENT_IMAGE_NAME}"
diagnostic_agent_image_digest     = "${AGENT_DIGEST}"
diagnostic_agent_ingress_host     = "diagnose-${ENVIRONMENT}.localhost"
EOF
fi

echo "Wrote ${TFVARS_PATH}"
echo "Pinned ${IN_CLUSTER_REGISTRY}/${IMAGE_NAME}@${DIGEST}"
if [[ -n "${AGENT_IMAGE_NAME}" ]]; then
  echo "Pinned ${IN_CLUSTER_REGISTRY}/${AGENT_IMAGE_NAME}@${AGENT_DIGEST}"
fi
