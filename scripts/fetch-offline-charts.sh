#!/usr/bin/env bash
set -euo pipefail

PROM_STACK_VERSION="${PROM_STACK_VERSION:-69.2.0}"
PROM_ADAPTER_VERSION="${PROM_ADAPTER_VERSION:-4.14.1}"
LOKI_STACK_VERSION="${LOKI_STACK_VERSION:-2.10.2}"

mkdir -p vendor

helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update
helm pull prometheus-community/kube-prometheus-stack \
  --version "${PROM_STACK_VERSION}" \
  --destination vendor

shasum -a 256 "vendor/kube-prometheus-stack-${PROM_STACK_VERSION}.tgz" \
  > "vendor/kube-prometheus-stack-${PROM_STACK_VERSION}.tgz.sha256"

helm pull prometheus-community/prometheus-adapter \
  --version "${PROM_ADAPTER_VERSION}" \
  --destination vendor

shasum -a 256 "vendor/prometheus-adapter-${PROM_ADAPTER_VERSION}.tgz" \
  > "vendor/prometheus-adapter-${PROM_ADAPTER_VERSION}.tgz.sha256"

helm pull grafana/loki-stack \
  --version "${LOKI_STACK_VERSION}" \
  --destination vendor

shasum -a 256 "vendor/loki-stack-${LOKI_STACK_VERSION}.tgz" \
  > "vendor/loki-stack-${LOKI_STACK_VERSION}.tgz.sha256"
