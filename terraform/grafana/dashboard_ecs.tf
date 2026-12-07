locals {
  ecs_services      = ["ollama", "open-webui", "keycloak", "prometheus", "grafana", "alloy"]
  ecs_all_services  = { ClusterName = "*", ServiceName = "*" }
  ecs_service_label = "$${PROP('Dim.ServiceName')}"

  ecs_timeseries = [
    { title = "CPU utilization", unit = "percent", namespace = "AWS/ECS", metric = "CPUUtilization", statistic = "Average" },
    { title = "Memory utilization", unit = "percent", namespace = "AWS/ECS", metric = "MemoryUtilization", statistic = "Average" },
    { title = "Running tasks", unit = "none", namespace = "ECS/ContainerInsights", metric = "RunningTaskCount", statistic = "Maximum" },
    { title = "Pending tasks", unit = "none", namespace = "ECS/ContainerInsights", metric = "PendingTaskCount", statistic = "Maximum" },
    { title = "Network in", unit = "Bps", namespace = "ECS/ContainerInsights", metric = "NetworkRxBytes", statistic = "Average" },
    { title = "Network out", unit = "Bps", namespace = "ECS/ContainerInsights", metric = "NetworkTxBytes", statistic = "Average" },
  ]

  ecs_dashboard = {
    uid           = "ecs"
    title         = "ECS services"
    tags          = ["task3", "infrastructure"]
    timezone      = "browser"
    refresh       = "1m"
    schemaVersion = 39
    time          = { from = "now-3h", to = "now" }
    templating    = { list = [] }

    panels = concat(
      [
        for i, service in local.ecs_services : {
          id         = 1 + i
          type       = "stat"
          title      = "${service} tasks"
          datasource = local.datasources.cloudwatch
          gridPos    = { h = 4, w = 4, x = i * 4, y = 0 }

          fieldConfig = {
            defaults = {
              unit       = "none"
              noValue    = "0"
              thresholds = { mode = "absolute", steps = [{ color = "red", value = null }, { color = "green", value = 1 }] }
            }
            overrides = []
          }

          options = {
            colorMode     = "background"
            graphMode     = "none"
            reduceOptions = { calcs = ["lastNotNull"], fields = "", values = false }
          }

          targets = [
            merge(local.cloudwatch_query, { refId = "A", namespace = "ECS/ContainerInsights", metricName = "RunningTaskCount", statistic = "Maximum", dimensions = { ClusterName = "*", ServiceName = service } }),
          ]
        }
      ],
      [
        for i, panel in local.ecs_timeseries : {
          id         = 10 + i
          type       = "timeseries"
          title      = panel.title
          datasource = local.datasources.cloudwatch
          gridPos    = { h = 8, w = 12, x = (i % 2) * 12, y = 4 + floor(i / 2) * 8 }

          fieldConfig = {
            defaults  = { unit = panel.unit }
            overrides = []
          }

          options = {
            legend = { displayMode = "table", placement = "right", showLegend = true, calcs = ["lastNotNull", "max"] }
          }

          targets = [
            merge(local.cloudwatch_query, { refId = "A", namespace = panel.namespace, metricName = panel.metric, statistic = panel.statistic, dimensions = local.ecs_all_services, label = local.ecs_service_label }),
          ]
        }
      ],
    )
  }
}

resource "grafana_dashboard" "ecs" {
  folder      = grafana_folder.infrastructure.uid
  config_json = jsonencode(local.ecs_dashboard)
  overwrite   = true
}
