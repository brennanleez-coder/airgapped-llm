#!/usr/bin/env bash
# Recover Terraform state when the cluster already has namespaces or Helm releases
# from a partial apply / missing tfstate (reused cluster, failed mid-apply, etc.).
#
# Run after: terraform init. Requires: kubectl, helm, terraform.
# Optional: TF_DIR (default: repo/infra/envs/dev). Optional: LLM_HELM_RELEASE when
# not using defaults (llm-dev for dev, llm-prod for prod inferred from TF_DIR).

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TF_DIR="${TF_DIR:-${ROOT}/infra/envs/dev}"

case "${TF_DIR}" in
  */infra/envs/prod | */infra/envs/prod/)
    LLM_HELM_RELEASE="${LLM_HELM_RELEASE:-llm-prod}"
    ;;
  *)
    LLM_HELM_RELEASE="${LLM_HELM_RELEASE:-llm-dev}"
    ;;
esac

MONITORING_NS="${MONITORING_NS:-monitoring}"
LLM_NS="${LLM_NS:-llm}"

import_ns_if_needed() {
  local addr="$1" ns="$2"
  if terraform -chdir="${TF_DIR}" state show "${addr}" >/dev/null 2>&1; then
    return 0
  fi
  if kubectl get ns "${ns}" >/dev/null 2>&1; then
    echo "==> terraform import ${addr} (namespace ${ns} already exists)"
    terraform -chdir="${TF_DIR}" import "${addr}" "${ns}"
  fi
}

import_helm_if_needed() {
  local addr="$1" namespace="$2" release="$3"
  if terraform -chdir="${TF_DIR}" state show "${addr}" >/dev/null 2>&1; then
    return 0
  fi
  if helm status -n "${namespace}" "${release}" >/dev/null 2>&1; then
    echo "==> terraform import ${addr} (Helm ${namespace}/${release} already exists)"
    terraform -chdir="${TF_DIR}" import "${addr}" "${namespace}/${release}"
  fi
}

command -v kubectl >/dev/null 2>&1 || {
  echo "error: kubectl required" >&2
  exit 1
}
command -v helm >/dev/null 2>&1 || {
  echo "error: helm required" >&2
  exit 1
}
command -v terraform >/dev/null 2>&1 || {
  echo "error: terraform required" >&2
  exit 1
}

import_ns_if_needed 'module.llm_stack.kubernetes_namespace.llm' "${LLM_NS}"
import_ns_if_needed 'module.llm_stack.kubernetes_namespace.monitoring' "${MONITORING_NS}"

# Order matches depends_on in modules/llm-stack/main.tf
import_helm_if_needed 'module.llm_stack.helm_release.loki' "${MONITORING_NS}" loki
import_helm_if_needed 'module.llm_stack.helm_release.prometheus' "${MONITORING_NS}" prometheus
import_helm_if_needed 'module.llm_stack.helm_release.prometheus_adapter' "${MONITORING_NS}" prometheus-adapter
import_helm_if_needed 'module.llm_stack.helm_release.llm' "${LLM_NS}" "${LLM_HELM_RELEASE}"
