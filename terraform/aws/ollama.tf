resource "aws_lb" "ollama" {
  name                       = "${lower(var.environment)}-ollama-alb"
  internal                   = true
  load_balancer_type         = "application"
  security_groups            = [aws_security_group.alb.id]
  subnets                    = module.network.private_subnet_ids
  drop_invalid_header_fields = true
  idle_timeout               = 900

  tags = {
    Name = "${var.environment}-ollama-alb"
  }
}

resource "aws_lb_target_group" "ollama" {
  name                          = "${lower(var.environment)}-ollama-tg"
  port                          = 11434
  protocol                      = "HTTP"
  target_type                   = "ip"
  vpc_id                        = module.network.vpc_id
  load_balancing_algorithm_type = "least_outstanding_requests"

  health_check {
    path                = "/"
    matcher             = "200"
    interval            = 15
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }
}

#tfsec:ignore:aws-elb-http-not-used
resource "aws_lb_listener" "ollama" {
  load_balancer_arn = aws_lb.ollama.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.ollama.arn
  }
}

module "ollama_service" {
  source = "./modules/ecs_service"

  environment                        = var.environment
  name                               = "ollama"
  cluster_name                       = module.ecs.cluster_name
  namespace_id                       = module.ecs.namespace_id
  cpu                                = var.ollama_cpu
  memory                             = var.ollama_memory
  desired_count                      = var.ollama_min_count
  execution_role_arn                 = module.ecs.execution_role_arns["ollama"]
  task_role_arn                      = module.ecs.task_role_arns["ollama"]
  subnet_ids                         = module.network.private_subnet_ids
  security_group_ids                 = [aws_security_group.app.id]
  enable_execute_command             = true
  health_check_grace_period_seconds  = 600
  capacity_provider                  = "FARGATE_SPOT"
  deployment_minimum_healthy_percent = 50
  deployment_maximum_percent         = 200

  load_balancer = {
    target_group_arn = aws_lb_target_group.ollama.arn
    container_name   = "ollama"
    container_port   = 11434
  }

  container_definitions = jsonencode([
    {
      name      = "ollama"
      image     = "${module.ecs.repository_urls["ollama"]}:${var.image_tag}"
      essential = true
      portMappings = [
        { containerPort = 11434, protocol = "tcp" },
      ]
      environment = [
        { name = "OLLAMA_NUM_PARALLEL", value = tostring(var.ollama_num_parallel) },
        { name = "OLLAMA_MAX_QUEUE", value = tostring(var.ollama_max_queue) },
        { name = "OLLAMA_NUM_THREAD", value = tostring(floor(var.ollama_cpu / 1024)) },
        { name = "OLLAMA_LOAD_TIMEOUT", value = "15m" },
      ]
      healthCheck = {
        command     = ["CMD-SHELL", "curl -fs http://localhost:11434/api/ps | grep -q \"$OLLAMA_MODEL\" || exit 1"]
        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 300
      }
      stopTimeout = 120
      restartPolicy = {
        enabled              = true
        restartAttemptPeriod = 60
      }
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = module.ecs.log_group_names["ollama"]
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "ollama"
        }
      }
    },
  ])
}

resource "aws_appautoscaling_target" "ollama" {
  service_namespace  = "ecs"
  resource_id        = "service/${module.ecs.cluster_name}/ollama"
  scalable_dimension = "ecs:service:DesiredCount"
  min_capacity       = var.ollama_min_count
  max_capacity       = var.ollama_max_count

  depends_on = [module.ollama_service]
}

resource "aws_appautoscaling_policy" "ollama_cpu" {
  name               = "${var.environment}-ollama-cpu-target"
  policy_type        = "TargetTrackingScaling"
  service_namespace  = aws_appautoscaling_target.ollama.service_namespace
  resource_id        = aws_appautoscaling_target.ollama.resource_id
  scalable_dimension = aws_appautoscaling_target.ollama.scalable_dimension

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }

    target_value       = var.ollama_cpu_target
    scale_in_cooldown  = 300
    scale_out_cooldown = 60
  }
}

resource "aws_appautoscaling_policy" "ollama_requests" {
  name               = "${var.environment}-ollama-requests-target"
  policy_type        = "TargetTrackingScaling"
  service_namespace  = aws_appautoscaling_target.ollama.service_namespace
  resource_id        = aws_appautoscaling_target.ollama.resource_id
  scalable_dimension = aws_appautoscaling_target.ollama.scalable_dimension

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ALBRequestCountPerTarget"
      resource_label         = "${aws_lb.ollama.arn_suffix}/${aws_lb_target_group.ollama.arn_suffix}"
    }

    target_value       = var.ollama_requests_target
    scale_in_cooldown  = 300
    scale_out_cooldown = 60
  }

  depends_on = [aws_lb_listener.ollama]
}
