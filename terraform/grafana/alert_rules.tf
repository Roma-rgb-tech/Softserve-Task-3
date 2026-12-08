locals {
  rds_dimensions = { DBInstanceIdentifier = "*" }
  alb_dimensions = { LoadBalancer = "*", TargetGroup = "*" }
  ecs_dimensions = { ClusterName = "*", ServiceName = "*" }

  db_rules = {
    "llm-test-db-high-cpu" = {
      queries    = { A = { namespace = "AWS/RDS", metric = "CPUUtilization", statistic = "Maximum", dimensions = local.rds_dimensions, period = 60 } }
      expression = "$A"
      operator   = "gt"
      threshold  = 80
      severity   = "high"
      no_data    = "NoData"
      summary    = "RDS {{ $labels.DBInstanceIdentifier }} CPU is {{ humanize $values.R.Value }}%"
    }
    "llm-test-db-high-memory" = {
      queries    = { A = { namespace = "AWS/RDS", metric = "FreeableMemory", statistic = "Minimum", dimensions = local.rds_dimensions, period = 60 } }
      expression = "$A"
      operator   = "lt"
      threshold  = 26214400
      severity   = "high"
      no_data    = "NoData"
      summary    = "RDS {{ $labels.DBInstanceIdentifier }} freeable memory is {{ humanize1024 $values.R.Value }}B"
    }
    "llm-test-db-high-storage" = {
      queries    = { A = { namespace = "AWS/RDS", metric = "FreeStorageSpace", statistic = "Minimum", dimensions = local.rds_dimensions, period = 60 } }
      expression = "$A"
      operator   = "lt"
      threshold  = 2147483648
      severity   = "high"
      no_data    = "NoData"
      summary    = "RDS {{ $labels.DBInstanceIdentifier }} free storage is {{ humanize1024 $values.R.Value }}B"
    }
  }

  elb_rules = {
    "llm-test-elb-high-host-count" = {
      queries    = { A = { namespace = "AWS/ApplicationELB", metric = "HealthyHostCount", statistic = "Minimum", dimensions = local.alb_dimensions, period = 60 } }
      expression = "$A"
      operator   = "lt"
      threshold  = 1
      severity   = "high"
      no_data    = "Alerting"
      summary    = "Healthy hosts in {{ $labels.TargetGroup }}: {{ $values.R.Value }}"
    }
    "llm-test-elb-medium-4XX-errors" = {
      queries    = { A = { namespace = "AWS/ApplicationELB", metric = "HTTPCode_Target_4XX_Count", statistic = "Sum", dimensions = local.alb_dimensions, period = 300 } }
      expression = "$A"
      operator   = "gt"
      threshold  = 50
      severity   = "medium"
      no_data    = "OK"
      summary    = "{{ $values.R.Value }} target 4XX responses in 5m on {{ $labels.TargetGroup }}"
    }
    "llm-test-elb-medium-5XX-errors" = {
      queries    = { A = { namespace = "AWS/ApplicationELB", metric = "HTTPCode_Target_5XX_Count", statistic = "Sum", dimensions = local.alb_dimensions, period = 300 } }
      expression = "$A"
      operator   = "gt"
      threshold  = 10
      severity   = "medium"
      no_data    = "OK"
      summary    = "{{ $values.R.Value }} target 5XX responses in 5m on {{ $labels.TargetGroup }}"
    }
  }

  ecs_rules = {
    "llm-test-ecs-high-missing-tasks" = {
      queries = {
        A = { namespace = "ECS/ContainerInsights", metric = "DesiredTaskCount", statistic = "Maximum", dimensions = local.ecs_dimensions, period = 60 }
        B = { namespace = "ECS/ContainerInsights", metric = "RunningTaskCount", statistic = "Minimum", dimensions = local.ecs_dimensions, period = 60 }
      }
      expression = "$A - $B"
      operator   = "gt"
      threshold  = 0
      severity   = "high"
      no_data    = "Alerting"
      summary    = "{{ $labels.ServiceName }} is missing {{ $values.R.Value }} of its desired tasks"
    }
  }

  rule_groups = {
    db  = local.db_rules
    elb = local.elb_rules
    ecs = local.ecs_rules
  }
}

resource "grafana_folder" "alerts" {
  title = "Alerts"
}

resource "grafana_rule_group" "this" {
  for_each         = local.rule_groups
  name             = each.key
  folder_uid       = grafana_folder.alerts.uid
  interval_seconds = 60

  dynamic "rule" {
    for_each = each.value

    content {
      name           = rule.key
      condition      = "C"
      for            = "5m"
      no_data_state  = rule.value.no_data
      exec_err_state = "Error"

      labels = {
        severity = rule.value.severity
      }

      annotations = {
        summary = rule.value.summary
      }

      dynamic "data" {
        for_each = rule.value.queries

        content {
          ref_id         = data.key
          datasource_uid = grafana_data_source.cloudwatch.uid

          relative_time_range {
            from = 900
            to   = 0
          }

          model = jsonencode(merge(local.cloudwatch_query, {
            refId      = data.key
            namespace  = data.value.namespace
            metricName = data.value.metric
            statistic  = data.value.statistic
            dimensions = data.value.dimensions
            period     = tostring(data.value.period)
          }))
        }
      }

      data {
        ref_id         = "M"
        datasource_uid = "__expr__"

        relative_time_range {
          from = 0
          to   = 0
        }

        model = jsonencode({
          refId      = "M"
          type       = "math"
          expression = rule.value.expression
        })
      }

      data {
        ref_id         = "R"
        datasource_uid = "__expr__"

        relative_time_range {
          from = 0
          to   = 0
        }

        model = jsonencode({
          refId      = "R"
          type       = "reduce"
          expression = "M"
          reducer    = "last"
          settings   = { mode = "dropNN" }
        })
      }

      data {
        ref_id         = "C"
        datasource_uid = "__expr__"

        relative_time_range {
          from = 0
          to   = 0
        }

        model = jsonencode({
          refId      = "C"
          type       = "threshold"
          expression = "R"
          conditions = [{
            evaluator = {
              type   = rule.value.operator
              params = [rule.value.threshold]
            }
          }]
        })
      }
    }
  }
}
