locals {
  open_webui_db_init = <<-EOT
    until pg_isready -q; do sleep 5; done
    psql -v ON_ERROR_STOP=1 -v password="$OPENWEBUI_DB_PASSWORD" <<'SQL'
    SELECT 'CREATE ROLE openwebui LOGIN' WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'openwebui')\gexec
    ALTER ROLE openwebui WITH PASSWORD :'password';
    GRANT openwebui TO CURRENT_USER;
    SELECT 'CREATE DATABASE openwebui OWNER openwebui' WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'openwebui')\gexec
    SQL
  EOT
}

resource "aws_vpc_security_group_ingress_rule" "efs_from_open_webui" {
  security_group_id            = module.efs.security_group_id
  description                  = "NFS from Open WebUI tasks"
  from_port                    = 2049
  to_port                      = 2049
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.open_webui.id
}

data "aws_iam_policy_document" "open_webui_execution" {
  statement {
    sid     = "ReadOpenWebUIParameters"
    actions = ["ssm:GetParameters"]
    resources = [
      aws_ssm_parameter.open_webui_database_url.arn,
      aws_ssm_parameter.open_webui_db_password.arn,
      aws_ssm_parameter.open_webui_secret_key.arn,
      aws_ssm_parameter.open_webui_oidc_client_secret.arn,
    ]
  }

  statement {
    sid       = "ReadDatabaseMasterSecret"
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [module.database.master_user_secret_arn]
  }
}

resource "aws_iam_role_policy" "open_webui_execution" {
  name   = "read-open-webui-secrets"
  role   = module.ecs.execution_role_names["open-webui"]
  policy = data.aws_iam_policy_document.open_webui_execution.json
}

data "aws_iam_policy_document" "open_webui_efs" {
  statement {
    sid = "MountOpenWebUIAccessPoint"
    actions = [
      "elasticfilesystem:ClientMount",
      "elasticfilesystem:ClientWrite",
      "elasticfilesystem:ClientRootAccess",
    ]
    resources = [module.efs.file_system_arn]

    condition {
      test     = "StringEquals"
      variable = "elasticfilesystem:AccessPointArn"
      values   = [module.efs.access_point_arns["open-webui"]]
    }
  }
}

resource "aws_iam_role_policy" "open_webui_efs" {
  name   = "mount-open-webui-access-point"
  role   = module.ecs.task_role_names["open-webui"]
  policy = data.aws_iam_policy_document.open_webui_efs.json
}

module "open_webui_service" {
  source = "./modules/ecs_service"

  environment                        = var.environment
  name                               = "open-webui"
  cluster_name                       = module.ecs.cluster_name
  namespace_id                       = module.ecs.namespace_id
  cpu                                = 1024
  memory                             = 2048
  execution_role_arn                 = module.ecs.execution_role_arns["open-webui"]
  task_role_arn                      = module.ecs.task_role_arns["open-webui"]
  subnet_ids                         = module.network.private_subnet_ids
  security_group_ids                 = [aws_security_group.open_webui.id]
  health_check_grace_period_seconds  = 600
  enable_execute_command             = true
  deployment_minimum_healthy_percent = 0
  deployment_maximum_percent         = 100

  load_balancer = {
    target_group_arn = module.web_alb.target_group_arns["open-webui"]
    container_name   = "open-webui"
    container_port   = 8080
  }

  efs_volumes = {
    open-webui-data = {
      file_system_id  = module.efs.file_system_id
      access_point_id = module.efs.access_point_ids["open-webui"]
    }
  }

  container_definitions = jsonencode([
    {
      name      = "db-init"
      image     = "public.ecr.aws/docker/library/postgres:17-alpine"
      essential = false
      command   = ["sh", "-c", local.open_webui_db_init]
      environment = [
        { name = "PGHOST", value = module.database.address },
        { name = "PGDATABASE", value = module.database.db_name },
        { name = "PGUSER", value = module.database.username },
        { name = "PGSSLMODE", value = "require" },
      ]
      secrets = [
        { name = "PGPASSWORD", valueFrom = "${module.database.master_user_secret_arn}:password::" },
        { name = "OPENWEBUI_DB_PASSWORD", valueFrom = aws_ssm_parameter.open_webui_db_password.arn },
      ]
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = module.ecs.log_group_names["open-webui"]
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "db-init"
        }
      }
    },
    {
      name      = "open-webui"
      image     = "${module.ecs.repository_urls["open-webui"]}:${var.image_tag}"
      essential = true
      dependsOn = [
        { containerName = "db-init", condition = "SUCCESS" },
      ]
      portMappings = [
        { containerPort = 8080, protocol = "tcp" },
      ]
      environment = [
        { name = "OLLAMA_BASE_URL", value = "http://${aws_lb.ollama.dns_name}" },
        { name = "AIOHTTP_CLIENT_TIMEOUT", value = "900" },
        { name = "ENABLE_PERSISTENT_CONFIG", value = "false" },
        { name = "ENABLE_TITLE_GENERATION", value = "false" },
        { name = "ENABLE_TAGS_GENERATION", value = "false" },
        { name = "ENABLE_FOLLOW_UP_GENERATION", value = "false" },
        { name = "ENABLE_SIGNUP", value = "false" },
        { name = "WEBUI_URL", value = module.web_alb.urls["open-webui"] },
        { name = "ENABLE_LOGIN_FORM", value = "false" },
        { name = "ENABLE_OAUTH_SIGNUP", value = "true" },
        { name = "OAUTH_MERGE_ACCOUNTS_BY_EMAIL", value = "true" },
        { name = "OAUTH_PROVIDER_NAME", value = "Keycloak" },
        { name = "OAUTH_CLIENT_ID", value = "open-webui" },
        { name = "OPENID_PROVIDER_URL", value = "http://keycloak.${module.ecs.namespace_name}:8080/realms/${var.keycloak_realm}/.well-known/openid-configuration" },
        { name = "OPENID_REDIRECT_URI", value = "${module.web_alb.urls["open-webui"]}/oauth/oidc/callback" },
        { name = "OAUTH_SCOPES", value = "openid email profile" },
        { name = "OAUTH_CODE_CHALLENGE_METHOD", value = "S256" },
        { name = "ENABLE_OAUTH_ROLE_MANAGEMENT", value = "true" },
        { name = "OAUTH_ROLES_CLAIM", value = "roles" },
        { name = "OAUTH_ALLOWED_ROLES", value = "viewer,editor,admin" },
        { name = "OAUTH_ADMIN_ROLES", value = "admin" },
        { name = "BYPASS_MODEL_ACCESS_CONTROL", value = "true" },
        { name = "ENABLE_OTEL", value = "true" },
        { name = "ENABLE_OTEL_METRICS", value = "true" },
        { name = "ENABLE_OTEL_TRACES", value = "false" },
        { name = "OTEL_METRICS_OTLP_SPAN_EXPORTER", value = "http" },
        { name = "OTEL_METRICS_EXPORTER_OTLP_ENDPOINT", value = "http://prometheus.${module.ecs.namespace_name}:9090/api/v1/otlp/v1/metrics" },
        { name = "OTEL_RESOURCE_ATTRIBUTES", value = "role=open-webui" },
        { name = "DATABASE_POOL_SIZE", value = "5" },
        { name = "DATABASE_POOL_MAX_OVERFLOW", value = "10" },
        { name = "DATABASE_POOL_TIMEOUT", value = "30" },
        { name = "DATABASE_POOL_RECYCLE", value = "1800" },
      ]
      secrets = [
        { name = "DATABASE_URL", valueFrom = aws_ssm_parameter.open_webui_database_url.arn },
        { name = "WEBUI_SECRET_KEY", valueFrom = aws_ssm_parameter.open_webui_secret_key.arn },
        { name = "OAUTH_CLIENT_SECRET", valueFrom = aws_ssm_parameter.open_webui_oidc_client_secret.arn },
      ]
      mountPoints = [
        { sourceVolume = "open-webui-data", containerPath = "/app/backend/data", readOnly = false },
      ]
      healthCheck = {
        command     = ["CMD-SHELL", "curl -sf http://localhost:8080/health || exit 1"]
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
          awslogs-group         = module.ecs.log_group_names["open-webui"]
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "open-webui"
        }
      }
    },
  ])

  depends_on = [
    module.efs,
    aws_iam_role_policy.open_webui_execution,
    aws_iam_role_policy.open_webui_efs,
    aws_vpc_security_group_ingress_rule.efs_from_open_webui,
  ]
}
