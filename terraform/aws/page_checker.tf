module "page_checker" {
  source = "./modules/page_checker"

  name                 = "${lower(var.environment)}-page-checker"
  vpc_id               = module.network.vpc_id
  subnet_ids           = module.network.private_subnet_ids
  alert_email          = var.alert_email
  layer_source_dir     = "${path.module}/../../lambda/layer/build"
  function_source_file = "${path.module}/../../lambda/page_checker/handler.py"

  sites = {
    chat     = "${module.web_alb.urls["open-webui"]}/health"
    grafana  = "${module.web_alb.urls["grafana"]}/api/health"
    keycloak = "${module.web_alb.urls["keycloak"]}/realms/master"
  }
}
