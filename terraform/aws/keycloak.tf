data "aws_iam_policy_document" "keycloak_execution" {
  statement {
    sid       = "ReadKeycloakDatabaseCredentials"
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [data.aws_secretsmanager_secret.keycloak_db.arn]
  }

  statement {
    sid       = "ReadKeycloakAdminPassword"
    actions   = ["ssm:GetParameters"]
    resources = [aws_ssm_parameter.keycloak_admin_password.arn]
  }
}

resource "aws_iam_role_policy" "keycloak_execution" {
  name   = "read-keycloak-secrets"
  role   = module.ecs.execution_role_names["keycloak"]
  policy = data.aws_iam_policy_document.keycloak_execution.json
}

module "keycloak_service" {
  source = "./modules/ecs_service"

  environment                        = var.environment
  name                               = "keycloak"
  cluster_name                       = module.ecs.cluster_name
  namespace_id                       = module.ecs.namespace_id
  cpu                                = 1024
  memory                             = 2048
  execution_role_arn                 = module.ecs.execution_role_arns["keycloak"]
  task_role_arn                      = module.ecs.task_role_arns["keycloak"]
  subnet_ids                         = module.network.private_subnet_ids
  security_group_ids                 = [aws_security_group.keycloak.id]
  health_check_grace_period_seconds  = 300
  enable_execute_command             = true
  deployment_minimum_healthy_percent = 0
  deployment_maximum_percent         = 100

  load_balancer = {
    target_group_arn = module.web_alb.target_group_arns["keycloak"]
    container_name   = "keycloak"
    container_port   = 8080
  }

  container_definitions = jsonencode([
    {
      name      = "keycloak"
      image     = "${module.ecs.repository_urls["keycloak"]}:${var.image_tag}"
      essential = true
      portMappings = [
        { containerPort = 8080, protocol = "tcp" },
        { containerPort = 9000, protocol = "tcp" },
      ]
      environment = [
        { name = "KC_DB_URL", value = "jdbc:postgresql://${module.database.address}:5432/keycloak?sslmode=require" },
        { name = "KC_HOSTNAME", value = "https://auth.${var.domain_name}" },
        { name = "KC_HOSTNAME_BACKCHANNEL_DYNAMIC", value = "true" },
        { name = "KC_HTTP_ENABLED", value = "true" },
        { name = "KC_PROXY_HEADERS", value = "xforwarded" },
        { name = "KC_BOOTSTRAP_ADMIN_USERNAME", value = "admin" },
        { name = "KC_DB_POOL_INITIAL_SIZE", value = "5" },
        { name = "KC_DB_POOL_MIN_SIZE", value = "5" },
        { name = "KC_DB_POOL_MAX_SIZE", value = "20" },
      ]
      secrets = [
        { name = "KC_DB_USERNAME", valueFrom = "${data.aws_secretsmanager_secret.keycloak_db.arn}:username::" },
        { name = "KC_DB_PASSWORD", valueFrom = "${data.aws_secretsmanager_secret.keycloak_db.arn}:password::" },
        { name = "KC_BOOTSTRAP_ADMIN_PASSWORD", valueFrom = aws_ssm_parameter.keycloak_admin_password.arn },
      ]
      healthCheck = {
        command     = ["CMD", "bash", "-c", "exec 3<>/dev/tcp/127.0.0.1/9000 && printf 'GET /health/ready HTTP/1.1\\r\\nHost: localhost\\r\\nConnection: close\\r\\n\\r\\n' >&3 && read -r status <&3 && [[ $status == *' 200 '* ]]"]
        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 300
      }
      restartPolicy = {
        enabled              = true
        restartAttemptPeriod = 60
      }
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = module.ecs.log_group_names["keycloak"]
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "keycloak"
        }
      }
    },
  ])

  depends_on = [aws_iam_role_policy.keycloak_execution]
}
