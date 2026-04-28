variable "environment" {
  description = "Environment name used for namespaces and release names."
  type        = string
}

variable "llm_namespace" {
  description = "Namespace for the inference service."
  type        = string
  default     = "llm"
}

variable "monitoring_namespace" {
  description = "Namespace for Prometheus and Grafana."
  type        = string
  default     = "monitoring"
}

variable "llm_helm_release_timeout_seconds" {
  description = "Helm upgrade wait timeout for the llm inference chart (image pull + vLLM/model startup often exceeds the provider default ~300s)."
  type        = number
  default     = 1800
}

variable "chart_path" {
  description = "Path to the local llm-inference Helm chart."
  type        = string
}

variable "prometheus_chart_path" {
  description = "Path to a vendored kube-prometheus-stack chart archive."
  type        = string
}

variable "prometheus_adapter_chart_path" {
  description = "Path to a vendored prometheus-adapter chart archive."
  type        = string
}

variable "loki_stack_chart_path" {
  description = "Path to a vendored loki-stack chart archive."
  type        = string
}

variable "grafana_dashboard_path" {
  description = "Path to the provisioned LLM observability Grafana dashboard JSON."
  type        = string
}

variable "grafana_logs_dashboard_path" {
  description = "Path to the provisioned LLM logs Grafana dashboard JSON."
  type        = string
}

variable "image_repository" {
  description = "Private registry repository, without tag or digest."
  type        = string
}

variable "image_digest" {
  description = "Immutable image digest from the private registry."
  type        = string
}

variable "model_served_name" {
  description = "Model name exposed through the OpenAI-compatible API."
  type        = string
}

variable "replica_count" {
  description = "Number of inference replicas."
  type        = number
}

variable "cpu_request" {
  description = "CPU request for each inference pod."
  type        = string
}

variable "cpu_limit" {
  description = "CPU limit for each inference pod."
  type        = string
}

variable "memory_request" {
  description = "Memory request for each inference pod."
  type        = string
}

variable "memory_limit" {
  description = "Memory limit for each inference pod."
  type        = string
}

variable "ingress_host" {
  description = "Host used by the k3d Traefik ingress."
  type        = string
}

variable "diagnostic_agent_image_repository" {
  description = "Private registry repository for the diagnostic agent image."
  type        = string
  default     = ""
}

variable "diagnostic_agent_image_digest" {
  description = "Immutable image digest for the diagnostic agent image."
  type        = string
  default     = ""
}

variable "diagnostic_agent_ingress_host" {
  description = "Host used by the diagnostic agent ingress."
  type        = string
  default     = "diagnose-dev.localhost"
}

variable "hpa_enabled" {
  description = "Whether to enable HPA for the inference deployment."
  type        = bool
  default     = true
}

variable "hpa_min_replicas" {
  description = "Minimum HPA replicas."
  type        = number
  default     = 1
}

variable "hpa_max_replicas" {
  description = "Maximum HPA replicas."
  type        = number
  default     = 8
}

variable "hpa_requests_per_second_target" {
  description = "Average HTTP requests/sec per inference pod for HPA (custom metric llm_requests_per_second)."
  type        = string
  default     = "3"
}
