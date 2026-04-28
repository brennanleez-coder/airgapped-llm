#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 3 ]]; then
  echo "Usage: $0 <model-id> <local-image-name> <tag>" >&2
  echo "Example: $0 Qwen/Qwen2.5-0.5B-Instruct vllm-dev 0.1.0" >&2
  exit 1
fi

MODEL_ID="$1"
IMAGE_NAME="$2"
TAG="$3"
REGISTRY="${REGISTRY:-127.0.0.1:5001}"
DOCKER_PLATFORM="${DOCKER_PLATFORM:-}"
DOCKER_PLATFORMS="${DOCKER_PLATFORMS:-}"
BUILDER_NAME="${BUILDER_NAME:-air-gapped-llm-builder-host}"

IMAGE_REF="${REGISTRY}/${IMAGE_NAME}:${TAG}"

if [[ -n "${DOCKER_PLATFORMS}" ]]; then
  if ! docker buildx inspect "${BUILDER_NAME}" >/dev/null 2>&1; then
    docker buildx create \
      --name "${BUILDER_NAME}" \
      --driver docker-container \
      --driver-opt network=host \
      --use
  else
    docker buildx use "${BUILDER_NAME}"
  fi
  docker buildx inspect --bootstrap >/dev/null

  docker buildx build \
    --platform "${DOCKER_PLATFORMS}" \
    --build-arg "MODEL_ID=${MODEL_ID}" \
    --build-arg "MODEL_DIR=/models/model" \
    -t "${IMAGE_REF}" \
    --push \
    images/vllm-model
  exit 0
fi

BUILD_ARGS=()
if [[ -n "${DOCKER_PLATFORM}" ]]; then
  BUILD_ARGS+=(--platform "${DOCKER_PLATFORM}")
fi

docker build "${BUILD_ARGS[@]}" \
  --build-arg "MODEL_ID=${MODEL_ID}" \
  --build-arg "MODEL_DIR=/models/model" \
  -t "${IMAGE_REF}" \
  images/vllm-model

docker push "${IMAGE_REF}"
