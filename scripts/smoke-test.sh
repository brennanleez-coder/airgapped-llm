#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${BASE_URL:-http://llm-dev.localhost:8080/v1}"
MODEL="${MODEL:-qwen2.5-0.5b-instruct}"

curl -fsS "${BASE_URL}/chat/completions" \
  -H 'Content-Type: application/json' \
  -d "{
    \"model\": \"${MODEL}\",
    \"messages\": [
      {\"role\": \"user\", \"content\": \"Reply with exactly: ok\"}
    ],
    \"max_tokens\": 8
  }"
