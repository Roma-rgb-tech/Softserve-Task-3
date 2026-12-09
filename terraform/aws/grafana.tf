resource "aws_vpc_security_group_ingress_rule" "grafana_from_web_alb" {
  security_group_id            = aws_security_group.grafana.id
  description                  = "Grafana from public ALB"
  from_port                    = 3000
  to_port                      = 3000
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.web_alb.id
}

resource "aws_vpc_security_group_ingress_rule" "grafana_from_prometheus" {
  security_group_id            = aws_security_group.grafana.id
  description                  = "Grafana metrics scraped by Prometheus"
  from_port                    = 3000
  to_port                      = 3000
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.prometheus.id
}

resource "aws_vpc_security_group_ingress_rule" "efs_from_grafana" {
  security_group_id            = module.efs.security_group_id
  description                  = "NFS from Grafana tasks"
  from_port                    = 2049
  to_port                      = 2049
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.grafana.id
}

data "aws_iam_policy_document" "grafana_execution" {
  statement {
    sid       = "ReadGrafanaAdminPassword"
    actions   = ["ssm:GetParameters"]
    resources = [aws_ssm_parameter.grafana_admin_password.arn]
  }
}

resource "aws_iam_role_policy" "grafana_execution" {
  name   = "read-grafana-secrets"
  role   = module.ecs.execution_role_names["grafana"]
  policy = data.aws_iam_policy_document.grafana_execution.json
}

#tfsec:ignore:aws-iam-no-policy-wildcards
data "aws_iam_policy_document" "grafana_task" {
  statement {
    sid       = "MountGrafanaAccessPoint"
    actions   = ["elasticfilesystem:ClientMount", "elasticfilesystem:ClientWrite"]
    resources = [module.efs.file_system_arn]

    condition {
      test     = "StringEquals"
      variable = "elasticfilesystem:AccessPointArn"
      values   = [module.efs.access_point_arns["grafana"]]
    }
  }

  statement {
    sid = "ReadCloudWatch"
    actions = [
      "cloudwatch:DescribeAlarmsForMetric",
      "cloudwatch:DescribeAlarmHistory",
      "cloudwatch:DescribeAlarms",
      "cloudwatch:ListMetrics",
      "cloudwatch:GetMetricData",
      "cloudwatch:GetMetricStatistics",
      "cloudwatch:GetInsightRuleReport",
      "ec2:DescribeTags",
      "ec2:DescribeInstances",
      "ec2:DescribeRegions",
      "tag:GetResources",
    ]
    resources = ["*"]
  }

  statement {
    sid       = "PublishAlerts"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.alerts.arn]
  }
}

resource "aws_iam_role_policy" "grafana_task" {
  name   = "grafana-access"
  role   = module.ecs.task_role_names["grafana"]
  policy = data.aws_iam_policy_document.grafana_task.json
}

module "grafana_service" {
  source = "./modules/ecs_service"

  environment                        = var.environment
  name                               = "grafana"
  cluster_name                       = module.ecs.cluster_name
  namespace_id                       = module.ecs.namespace_id
  cpu                                = 256
  memory                             = 1024
  execution_role_arn                 = module.ecs.execution_role_arns["grafana"]
  task_role_arn                      = module.ecs.task_role_arns["grafana"]
  subnet_ids                         = module.network.private_subnet_ids
  security_group_ids                 = [aws_security_group.grafana.id]
  health_check_grace_period_seconds  = 300
  enable_execute_command             = true
  deployment_minimum_healthy_percent = 0
  deployment_maximum_percent         = 100

  load_balancer = {
    target_group_arn = module.web_alb.target_group_arns["grafana"]
    container_name   = "grafana"
    container_port   = 3000
  }

  efs_volumes = {
    grafana-data = {
      file_system_id  = module.efs.file_system_id
      access_point_id = module.efs.access_point_ids["grafana"]
    }
  }

  container_definitions = jsonencode([
    {
      name      = "grafana"
      image     = "${module.ecs.repository_urls["grafana"]}:${var.image_tag}"
      essential = true
      portMappings = [
        { containerPort = 3000, protocol = "tcp" },
      ]
      environment = [
        { name = "GF_SERVER_ROOT_URL", value = module.web_alb.urls["grafana"] },
        { name = "GF_SECURITY_ADMIN_USER", value = "admin" },
        { name = "AWS_REGION", value = var.aws_region },
      ]
      secrets = [
        { name = "GF_SECURITY_ADMIN_PASSWORD", valueFrom = aws_ssm_parameter.grafana_admin_password.arn },
      ]
      mountPoints = [
        { sourceVolume = "grafana-data", containerPath = "/var/lib/grafana", readOnly = false },
      ]
      healthCheck = {
        command     = ["CMD-SHELL", "wget -q -O /dev/null http://localhost:3000/api/health || exit 1"]
        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 60
      }
      restartPolicy = {
        enabled              = true
        restartAttemptPeriod = 60
      }
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = module.ecs.log_group_names["grafana"]
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "grafana"
        }
      }
    },
  ])

  depends_on = [
    module.efs,
    aws_iam_role_policy.grafana_execution,
    aws_iam_role_policy.grafana_task,
    aws_vpc_security_group_ingress_rule.efs_from_grafana,
  ]
}
