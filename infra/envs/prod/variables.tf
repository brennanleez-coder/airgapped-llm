variable "image_repository" {
  type = string
}

variable "image_digest" {
  type = string
}

variable "model_served_name" {
  type    = string
  default = "tinyllama-1.1b-chat"
}

variable "replica_count" {
  type    = number
  default = 2
}

variable "cpu_request" {
  type    = string
  default = "2"
}

variable "cpu_limit" {
  type    = string
  default = "4"
}

variable "memory_request" {
  type    = string
  default = "6Gi"
}

variable "memory_limit" {
  type    = string
  default = "10Gi"
}

variable "ingress_host" {
  type    = string
  default = "llm-prod.localhost"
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
  default = "diagnose-prod.localhost"
}

variable "hpa_enabled" {
  type    = bool
  default = true
}

variable "hpa_min_replicas" {
  type    = number
  default = 2
}

variable "hpa_max_replicas" {
  type    = number
  default = 5
}

variable "hpa_requests_per_second_target" {
  type        = string
  description = "HPA target: average inference HTTP requests/sec per pod."
  default     = "10"
}

variable "llm_helm_release_timeout_seconds" {
  type        = number
  description = "Helm wait timeout for the llm chart (seconds); raise if apply hits context deadline exceeded during rollout."
  default     = 1800
}
