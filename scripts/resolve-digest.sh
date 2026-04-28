#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <image-ref-with-tag>" >&2
  echo "Example: $0 127.0.0.1:5001/vllm-dev:0.1.0" >&2
  exit 1
fi

IMAGE_REF="$1"

if command -v skopeo >/dev/null 2>&1; then
  skopeo inspect "docker://${IMAGE_REF}" | jq -r '.Digest'
elif docker buildx imagetools inspect "${IMAGE_REF}" >/dev/null 2>&1; then
  docker buildx imagetools inspect "${IMAGE_REF}" | awk '/^Digest:/ {print $2; exit}'
else
  docker inspect --format='{{index .RepoDigests 0}}' "${IMAGE_REF}" | awk -F@ '{print $2}'
fi
