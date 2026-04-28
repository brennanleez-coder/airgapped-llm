#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="${NAMESPACE:-monitoring}"
SERVICE="${SERVICE:-prometheus-grafana}"
LOCAL_PORT="${GRAFANA_PORT:-3000}"
REMOTE_PORT="${GRAFANA_REMOTE_PORT:-80}"
PID_FILE="${PID_FILE:-.grafana-port-forward.pid}"
LOG_FILE="${LOG_FILE:-.grafana-port-forward.log}"

if [[ -f "${PID_FILE}" ]]; then
  PID="$(cat "${PID_FILE}")"
  if kill -0 "${PID}" >/dev/null 2>&1; then
    echo "Grafana port-forward already running on http://localhost:${LOCAL_PORT} (pid ${PID})"
    exit 0
  fi
  rm -f "${PID_FILE}"
fi

kubectl -n "${NAMESPACE}" rollout status deployment/prometheus-grafana --timeout=120s

nohup kubectl -n "${NAMESPACE}" port-forward "svc/${SERVICE}" "${LOCAL_PORT}:${REMOTE_PORT}" \
  > "${LOG_FILE}" 2>&1 &

PID="$!"
echo "${PID}" > "${PID_FILE}"

sleep 2
if ! kill -0 "${PID}" >/dev/null 2>&1; then
  rm -f "${PID_FILE}"
  echo "Grafana port-forward failed. Logs:" >&2
  sed -n '1,120p' "${LOG_FILE}" >&2
  exit 1
fi

echo "Grafana available at http://localhost:${LOCAL_PORT} (pid ${PID})"
echo "Logs: ${LOG_FILE}"
