resource "aws_vpc_security_group_ingress_rule" "efs_from_prometheus" {
  security_group_id            = module.efs.security_group_id
  description                  = "NFS from Prometheus tasks"
  from_port                    = 2049
  to_port                      = 2049
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.prometheus.id
}

data "aws_iam_policy_document" "prometheus_efs" {
  statement {
    sid       = "MountPrometheusAccessPoint"
    actions   = ["elasticfilesystem:ClientMount", "elasticfilesystem:ClientWrite"]
    resources = [module.efs.file_system_arn]

    condition {
      test     = "StringEquals"
      variable = "elasticfilesystem:AccessPointArn"
      values   = [module.efs.access_point_arns["prometheus"]]
    }
  }
}

resource "aws_iam_role_policy" "prometheus_efs" {
  name   = "mount-prometheus-access-point"
  role   = module.ecs.task_role_names["prometheus"]
  policy = data.aws_iam_policy_document.prometheus_efs.json
}

module "prometheus_service" {
  source = "./modules/ecs_service"

  environment                        = var.environment
  name                               = "prometheus"
  cluster_name                       = module.ecs.cluster_name
  namespace_id                       = module.ecs.namespace_id
  cpu                                = 512
  memory                             = 1024
  execution_role_arn                 = module.ecs.execution_role_arns["prometheus"]
  task_role_arn                      = module.ecs.task_role_arns["prometheus"]
  subnet_ids                         = module.network.private_subnet_ids
  security_group_ids                 = [aws_security_group.prometheus.id]
  enable_execute_command             = true
  deployment_minimum_healthy_percent = 0
  deployment_maximum_percent         = 100

  efs_volumes = {
    prometheus-data = {
      file_system_id  = module.efs.file_system_id
      access_point_id = module.efs.access_point_ids["prometheus"]
    }
  }

  container_definitions = jsonencode([
    {
      name      = "prometheus"
      image     = "${module.ecs.repository_urls["prometheus"]}:${var.image_tag}"
      essential = true
      portMappings = [
        { containerPort = 9090, protocol = "tcp" },
      ]
      mountPoints = [
        { sourceVolume = "prometheus-data", containerPath = "/prometheus", readOnly = false },
      ]
      healthCheck = {
        command     = ["CMD-SHELL", "wget -q -O /dev/null http://localhost:9090/-/ready || exit 1"]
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
          awslogs-group         = module.ecs.log_group_names["prometheus"]
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "prometheus"
        }
      }
    },
  ])

  depends_on = [
    module.efs,
    aws_iam_role_policy.prometheus_efs,
    aws_vpc_security_group_ingress_rule.efs_from_prometheus,
  ]
}
