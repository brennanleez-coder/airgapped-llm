variable "image_repository" {
  type = string
}

variable "image_digest" {
  type = string
}

variable "model_served_name" {
  type    = string
  default = "qwen2.5-0.5b-instruct"
}

variable "replica_count" {
  type    = number
  default = 1
}

variable "cpu_request" {
  type    = string
  default = "1"
}

variable "cpu_limit" {
  type    = string
  default = "2"
}

variable "memory_request" {
  type    = string
  default = "4Gi"
}

variable "memory_limit" {
  type    = string
  default = "6Gi"
}

variable "ingress_host" {
  type    = string
  default = "llm-dev.localhost"
}

variable "diagnostic_agent_image_repository" {
  type    = string
  default = ""
}

variable "diagnostic_agent_image_digest" {
  type    = string
  default = ""
}

variable "diagnostic_agent_ingress_host" {
  type    = string
  default = "diagnose-dev.localhost"
}

variable "hpa_enabled" {
  type    = bool
  default = true
}

variable "hpa_min_replicas" {
  type    = number
  default = 1
}

variable "hpa_max_replicas" {
  type        = number
  description = "Upper bound when scaling out under load."
  default     = 8
}

variable "hpa_requests_per_second_target" {
  type        = string
  description = "HPA target: average inference HTTP requests/sec per pod."
  default     = "3"
}

variable "llm_helm_release_timeout_seconds" {
  type        = number
  description = "Helm wait timeout for the llm chart (seconds); raise if apply hits context deadline exceeded during rollout."
  default     = 1800
}
