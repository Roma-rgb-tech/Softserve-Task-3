#tfsec:ignore:aws-iam-no-policy-wildcards
data "aws_iam_policy_document" "alloy_task" {
  statement {
    sid = "ReadCloudWatch"
    actions = [
      "cloudwatch:GetMetricData",
      "cloudwatch:GetMetricsStatistics",
      "cloudwatch:ListMetrics",
      "tag:GetResources",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "alloy_task" {
  name   = "read-cloudwatch"
  role   = module.ecs.task_role_names["alloy"]
  policy = data.aws_iam_policy_document.alloy_task.json
}

module "alloy_service" {
  source = "./modules/ecs_service"

  environment                        = var.environment
  name                               = "alloy"
  cluster_name                       = module.ecs.cluster_name
  namespace_id                       = module.ecs.namespace_id
  cpu                                = 256
  memory                             = 512
  execution_role_arn                 = module.ecs.execution_role_arns["alloy"]
  task_role_arn                      = module.ecs.task_role_arns["alloy"]
  subnet_ids                         = module.network.private_subnet_ids
  security_group_ids                 = [aws_security_group.alloy.id]
  deployment_minimum_healthy_percent = 0
  deployment_maximum_percent         = 100

  container_definitions = jsonencode([
    {
      name      = "alloy"
      image     = "${module.ecs.repository_urls["alloy"]}:${var.image_tag}"
      essential = true
      environment = [
        { name = "AWS_REGION", value = var.aws_region },
        { name = "PROMETHEUS_REMOTE_WRITE_URL", value = "http://prometheus.${module.ecs.namespace_name}:9090/api/v1/write" },
      ]
      restartPolicy = {
        enabled              = true
        restartAttemptPeriod = 60
      }
    },
  ])

  depends_on = [aws_iam_role_policy.alloy_task]
}
