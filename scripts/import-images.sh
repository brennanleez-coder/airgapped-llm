#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 3 ]]; then
  echo "Usage: $0 <images-tar> <private-registry> <source-image-ref> [source-image-ref ...]" >&2
  echo "Example: $0 images.tar registry.local:5000 vllm-dev:0.1.0" >&2
  exit 1
fi

IMAGES_TAR="$1"
PRIVATE_REGISTRY="$2"
shift 2

shasum -a 256 -c "${IMAGES_TAR}.sha256"
docker load -i "${IMAGES_TAR}"

for SOURCE_REF in "$@"; do
  IMAGE_WITH_TAG="${SOURCE_REF##*/}"
  TARGET_REF="${PRIVATE_REGISTRY}/${IMAGE_WITH_TAG}"
  docker tag "${SOURCE_REF}" "${TARGET_REF}"
  docker push "${TARGET_REF}"
  echo "Mirrored ${SOURCE_REF} -> ${TARGET_REF}"
done
