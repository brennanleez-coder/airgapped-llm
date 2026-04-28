output "llm_namespace" {
  value = kubernetes_namespace.llm.metadata[0].name
}

output "llm_release_name" {
  value = helm_release.llm.name
}

output "openai_base_url" {
  value = "http://${var.ingress_host}/v1"
}
