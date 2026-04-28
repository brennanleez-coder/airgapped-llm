#!/usr/bin/env bash
set -euo pipefail

PID_FILE="${PID_FILE:-.grafana-port-forward.pid}"

if [[ ! -f "${PID_FILE}" ]]; then
  echo "No Grafana port-forward PID file found"
  exit 0
fi

PID="$(cat "${PID_FILE}")"
if kill -0 "${PID}" >/dev/null 2>&1; then
  kill "${PID}"
  echo "Stopped Grafana port-forward pid ${PID}"
else
  echo "Grafana port-forward pid ${PID} is not running"
fi

rm -f "${PID_FILE}"
