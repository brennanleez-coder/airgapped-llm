module "llm_stack" {
  source = "../../modules/llm-stack"

  environment                       = "prod"
  chart_path                        = "../../../charts/llm-inference"
  prometheus_chart_path             = "../../../vendor/kube-prometheus-stack-69.2.0.tgz"
  prometheus_adapter_chart_path     = "../../../vendor/prometheus-adapter-4.14.1.tgz"
  loki_stack_chart_path             = "../../../vendor/loki-stack-2.10.2.tgz"
  grafana_dashboard_path            = abspath("${path.root}/../../../dashboards/llm-observability.json")
  grafana_logs_dashboard_path       = abspath("${path.root}/../../../dashboards/llm-logs.json")
  image_repository                  = var.image_repository
  image_digest                      = var.image_digest
  model_served_name                 = var.model_served_name
  replica_count                     = var.replica_count
  cpu_request                       = var.cpu_request
  cpu_limit                         = var.cpu_limit
  memory_request                    = var.memory_request
  memory_limit                      = var.memory_limit
  ingress_host                      = var.ingress_host
  diagnostic_agent_image_repository = var.diagnostic_agent_image_repository
  diagnostic_agent_image_digest     = var.diagnostic_agent_image_digest
  diagnostic_agent_ingress_host     = var.diagnostic_agent_ingress_host
  hpa_enabled                       = var.hpa_enabled
  hpa_min_replicas                  = var.hpa_min_replicas
  hpa_max_replicas                  = var.hpa_max_replicas
  hpa_requests_per_second_target       = var.hpa_requests_per_second_target
  llm_helm_release_timeout_seconds     = var.llm_helm_release_timeout_seconds
}
