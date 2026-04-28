#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "Usage: $0 <image-name> <tag>" >&2
  echo "Example: $0 diagnostic-agent-dev 0.1.0" >&2
  exit 1
fi

IMAGE_NAME="$1"
TAG="$2"
REGISTRY="${REGISTRY:-127.0.0.1:5001}"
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
    -t "${IMAGE_REF}" \
    --push \
    images/diagnostic-agent
  exit 0
fi

docker build -t "${IMAGE_REF}" images/diagnostic-agent
docker push "${IMAGE_REF}"
