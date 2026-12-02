resource "random_password" "grafana_admin" {
  length  = 32
  special = false
}

#tfsec:ignore:aws-ssm-secret-use-customer-key
resource "aws_ssm_parameter" "grafana_admin_password" {
  name  = "/${lower(var.environment)}/grafana/admin-password"
  type  = "SecureString"
  value = random_password.grafana_admin.result

  tags = {
    Name = "${var.environment}-grafana-admin-password"
  }
}

#tfsec:ignore:aws-ssm-secret-use-customer-key
resource "aws_ssm_parameter" "slack_webhook_url" {
  name  = "/${lower(var.environment)}/alertmanager/slack-webhook-url"
  type  = "SecureString"
  value = var.slack_webhook_url

  tags = {
    Name = "${var.environment}-slack-webhook-url"
  }
}

resource "random_password" "open_webui_db" {
  length  = 32
  special = false
}

#tfsec:ignore:aws-ssm-secret-use-customer-key
resource "aws_ssm_parameter" "open_webui_db_password" {
  name  = "/${lower(var.environment)}/open-webui/db-password"
  type  = "SecureString"
  value = random_password.open_webui_db.result

  tags = {
    Name = "${var.environment}-open-webui-db-password"
  }
}

#tfsec:ignore:aws-ssm-secret-use-customer-key
resource "aws_ssm_parameter" "open_webui_database_url" {
  name  = "/${lower(var.environment)}/open-webui/database-url"
  type  = "SecureString"
  value = "postgresql://openwebui:${random_password.open_webui_db.result}@${module.database.address}:5432/openwebui?sslmode=require"

  tags = {
    Name = "${var.environment}-open-webui-database-url"
  }
}

#tfsec:ignore:aws-ssm-secret-use-customer-key
resource "aws_ssm_parameter" "open_webui_secret_key" {
  name  = "/${lower(var.environment)}/open-webui/secret-key"
  type  = "SecureString"
  value = var.open_webui_secret_key

  tags = {
    Name = "${var.environment}-open-webui-secret-key"
  }
}

#tfsec:ignore:aws-ssm-secret-use-customer-key
resource "aws_ssm_parameter" "keycloak_admin_password" {
  name  = "/${lower(var.environment)}/keycloak/admin-password"
  type  = "SecureString"
  value = var.keycloak_admin_password

  tags = {
    Name = "${var.environment}-keycloak-admin-password"
  }
}

data "aws_secretsmanager_secret" "keycloak_db" {
  name = "llm/keycloak/db"
}

resource "random_password" "grafana_oidc_client_secret" {
  length  = 48
  special = false
}

resource "random_password" "open_webui_oidc_client_secret" {
  length  = 48
  special = false
}

#tfsec:ignore:aws-ssm-secret-use-customer-key
resource "aws_ssm_parameter" "grafana_oidc_client_secret" {
  name  = "/${lower(var.environment)}/keycloak/grafana-client-secret"
  type  = "SecureString"
  value = random_password.grafana_oidc_client_secret.result

  tags = {
    Name = "${var.environment}-keycloak-grafana-client-secret"
  }
}

#tfsec:ignore:aws-ssm-secret-use-customer-key
resource "aws_ssm_parameter" "open_webui_oidc_client_secret" {
  name  = "/${lower(var.environment)}/keycloak/open-webui-client-secret"
  type  = "SecureString"
  value = random_password.open_webui_oidc_client_secret.result

  tags = {
    Name = "${var.environment}-keycloak-open-webui-client-secret"
  }
}
