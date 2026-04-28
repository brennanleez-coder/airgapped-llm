#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 2 ]]; then
  echo "Usage: $0 <output-tar> <image-ref> [image-ref ...]" >&2
  echo "Example: $0 images.tar 127.0.0.1:5001/vllm-dev:0.1.0" >&2
  exit 1
fi

OUTPUT_TAR="$1"
shift

docker save "$@" -o "${OUTPUT_TAR}"
shasum -a 256 "${OUTPUT_TAR}" > "${OUTPUT_TAR}.sha256"

echo "Wrote ${OUTPUT_TAR}"
echo "Wrote ${OUTPUT_TAR}.sha256"
