resource "kubernetes_namespace" "llm" {
  metadata {
    name = var.llm_namespace
  }
}

resource "kubernetes_namespace" "monitoring" {
  metadata {
    name = var.monitoring_namespace
  }
}

locals {
  chart_content_hash = sha256(join("", [
    for file in sort(fileset(var.chart_path, "**")) :
    filesha256("${var.chart_path}/${file}")
  ]))
}

resource "helm_release" "prometheus" {
  name      = "prometheus"
  chart     = var.prometheus_chart_path
  namespace = kubernetes_namespace.monitoring.metadata[0].name

  values = [
    yamlencode({
      grafana = {
        enabled = true
        # Let kube-prometheus-stack provision the default Prometheus datasource
        # (see templates/grafana/configmaps-datasources.yaml). Do not disable it.
        additionalDataSources = [
          {
            name      = "Loki"
            uid       = "loki"
            type      = "loki"
            access    = "proxy"
            url       = "http://loki.${var.monitoring_namespace}.svc:3100"
            isDefault = false
          }
        ]
        dashboardProviders = {
          "dashboardproviders.yaml" = {
            apiVersion = 1
            providers = [
              {
                name            = "default"
                orgId           = 1
                folder          = "Air-Gapped LLM"
                type            = "file"
                disableDeletion = false
                editable        = true
                options = {
                  path = "/var/lib/grafana/dashboards/default"
                }
              }
            ]
          }
        }
        dashboards = {
          default = {
            llm-observability = {
              json = file(var.grafana_dashboard_path)
            }
            llm-logs = {
              json = file(var.grafana_logs_dashboard_path)
            }
          }
        }
      }
      prometheus = {
        prometheusSpec = {
          podMonitorSelectorNilUsesHelmValues     = false
          serviceMonitorSelectorNilUsesHelmValues = false
        }
      }
    })
  ]

  depends_on = [helm_release.loki]
}

resource "helm_release" "loki" {
  name      = "loki"
  chart     = var.loki_stack_chart_path
  namespace = kubernetes_namespace.monitoring.metadata[0].name

  values = [
    yamlencode({
      # Bundled Grafana off; also disable datasource sidecar ConfigMap so we do
      # not get a Loki-only datasource that steals default and hides Prometheus.
      grafana = {
        enabled = false
        sidecar = {
          datasources = {
            enabled = false
          }
        }
      }
      prometheus = {
        enabled = false
      }
      loki = {
        enabled = true
        persistence = {
          enabled = false
        }
      }
      promtail = {
        enabled = true
      }
    })
  ]
}

resource "helm_release" "prometheus_adapter" {
  name      = "prometheus-adapter"
  chart     = var.prometheus_adapter_chart_path
  namespace = kubernetes_namespace.monitoring.metadata[0].name

  values = [
    yamlencode({
      prometheus = {
        url  = "http://prometheus-kube-prometheus-prometheus.${var.monitoring_namespace}.svc"
        port = 9090
      }
      rules = {
        default = false
        custom = [
          {
            seriesQuery = "llm_generated_tokens_total{namespace!=\"\",pod!=\"\"}"
            resources = {
              overrides = {
                namespace = {
                  resource = "namespace"
                }
                pod = {
                  resource = "pod"
                }
              }
            }
            name = {
              matches = "llm_generated_tokens_total"
              as      = "llm_tokens_per_second"
            }
            metricsQuery = "sum(rate(<<.Series>>{<<.LabelMatchers>>}[1m])) by (<<.GroupBy>>)"
          },
          {
            seriesQuery = "llm_requests_total{namespace!=\"\",pod!=\"\"}"
            resources = {
              overrides = {
                namespace = {
                  resource = "namespace"
                }
                pod = {
                  resource = "pod"
                }
              }
            }
            name = {
              matches = "llm_requests_total"
              as      = "llm_requests_per_second"
            }
            metricsQuery = "sum(rate(<<.Series>>{<<.LabelMatchers>>}[1m])) by (<<.GroupBy>>)"
          }
        ]
      }
    })
  ]

  depends_on = [helm_release.prometheus]
}

resource "helm_release" "llm" {
  name      = "llm-${var.environment}"
  chart     = var.chart_path
  namespace = kubernetes_namespace.llm.metadata[0].name
  timeout   = var.llm_helm_release_timeout_seconds

  values = [
    yamlencode({
      chartContentHash = local.chart_content_hash
      replicaCount     = var.replica_count
      image = {
        repository = var.image_repository
        digest     = var.image_digest
        tag        = ""
      }
      model = {
        path       = "/models/model"
        servedName = var.model_served_name
      }
      ingress = {
        enabled   = true
        className = "traefik"
        host      = var.ingress_host
        path      = "/"
      }
      resources = {
        requests = {
          cpu    = var.cpu_request
          memory = var.memory_request
        }
        limits = {
          cpu    = var.cpu_limit
          memory = var.memory_limit
        }
      }
      podMonitor = {
        enabled = true
        labels = {
          release = "prometheus"
        }
      }
      autoscaling = {
        enabled                 = var.hpa_enabled
        minReplicas             = var.hpa_min_replicas
        maxReplicas             = var.hpa_max_replicas
        requestsPerSecondTarget = var.hpa_requests_per_second_target
      }
      diagnosticAgent = {
        enabled = var.diagnostic_agent_image_digest != ""
        image = {
          repository = var.diagnostic_agent_image_repository
          digest     = var.diagnostic_agent_image_digest
          tag        = ""
        }
        ingress = {
          enabled   = true
          className = "traefik"
          host      = var.diagnostic_agent_ingress_host
          path      = "/"
        }
      }
    })
  ]

  depends_on = [helm_release.prometheus_adapter]
}
