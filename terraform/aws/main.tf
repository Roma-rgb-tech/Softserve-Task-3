module "network" {
  source = "./modules/network"

  environment          = var.environment
  vpc_cidr             = var.vpc_cidr
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
  db_subnet_cidrs      = var.db_subnet_cidrs
  availability_zones   = var.availability_zones
  enable_nat_gateway   = var.enable_nat_gateway
  db_client_cidrs      = concat(var.private_subnet_cidrs, [var.public_subnet_cidrs[0]])
}

module "ecs" {
  source = "./modules/ecs"

  environment   = var.environment
  vpc_id        = module.network.vpc_id
  services      = ["ollama", "open-webui", "prometheus", "grafana", "keycloak", "alloy"]
  exec_services = ["keycloak", "prometheus", "grafana", "open-webui", "ollama"]
}

module "efs" {
  source = "./modules/efs"

  environment = var.environment
  vpc_id      = module.network.vpc_id
  subnet_ids  = module.network.private_subnet_ids

  access_points = {
    prometheus = { path = "/prometheus", uid = 65534, gid = 65534 }
    grafana    = { path = "/grafana", uid = 472, gid = 0 }
    open-webui = { path = "/open-webui", uid = 0, gid = 0 }
  }
}

module "database" {
  source = "./modules/database"

  environment        = var.environment
  subnet_ids         = module.network.db_subnet_ids
  security_group_ids = [aws_security_group.db.id]
  instance_class     = var.db_instance_class
}

module "web_alb" {
  source = "./modules/web_alb"

  environment        = var.environment
  vpc_id             = module.network.vpc_id
  subnet_ids         = module.network.public_subnet_ids
  security_group_ids = [aws_security_group.web_alb.id]
  certificate_arn    = aws_acm_certificate_validation.main.certificate_arn
  zone_id            = aws_route53_zone.main.zone_id
  domain_name        = var.domain_name

  services = {
    grafana = {
      subdomain         = "grafana"
      port              = 3000
      priority          = 10
      health_check_path = "/api/health"
      target_type       = "ip"
    }
    open-webui = {
      subdomain         = "chat"
      port              = 8080
      priority          = 20
      health_check_path = "/health"
      target_type       = "ip"
    }
    keycloak = {
      subdomain         = "auth"
      port              = 8080
      priority          = 30
      health_check_path = "/health/ready"
      health_check_port = "9000"
      target_type       = "ip"
    }
  }

  targets = {}
}
