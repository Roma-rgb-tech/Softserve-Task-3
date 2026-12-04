variable "environment" {
  description = "Environment name used as a prefix for the task family"
  type        = string
}

variable "name" {
  description = "Service name, also used as the Cloud Map record"
  type        = string
}

variable "cluster_name" {
  description = "ECS cluster that runs the service"
  type        = string
}

variable "namespace_id" {
  description = "Cloud Map namespace where the service registers its tasks"
  type        = string
}

variable "cpu" {
  description = "Task CPU units"
  type        = number
}

variable "memory" {
  description = "Task memory in MiB"
  type        = number
}

variable "desired_count" {
  description = "Number of running tasks"
  type        = number
  default     = 1
}

variable "execution_role_arn" {
  description = "Role ECS uses to pull images, read secrets and write logs"
  type        = string
}

variable "task_role_arn" {
  description = "Role the application uses to call AWS APIs"
  type        = string
}

variable "container_definitions" {
  description = "Container definitions as a JSON string"
  type        = string
}

variable "subnet_ids" {
  description = "Private subnets for the task network interfaces"
  type        = list(string)
}

variable "security_group_ids" {
  description = "Security groups attached to the tasks"
  type        = list(string)
}

variable "load_balancer" {
  description = "Target group that receives traffic from the load balancer"
  type = object({
    target_group_arn = string
    container_name   = string
    container_port   = number
  })
  default = null
}

variable "health_check_grace_period_seconds" {
  description = "Time to ignore failing load balancer health checks after a task starts"
  type        = number
  default     = 120
}

variable "enable_execute_command" {
  description = "Allow interactive shell sessions into the tasks with ECS Exec"
  type        = bool
  default     = false
}

variable "efs_volumes" {
  description = "EFS access points mounted into the task, keyed by volume name"
  type = map(object({
    file_system_id  = string
    access_point_id = string
  }))
  default = {}
}

variable "deployment_minimum_healthy_percent" {
  description = "Lower limit of running tasks during a deployment, as a percent of the desired count"
  type        = number
  default     = 100
}

variable "deployment_maximum_percent" {
  description = "Upper limit of running tasks during a deployment, as a percent of the desired count"
  type        = number
  default     = 200
}

variable "capacity_provider" {
  description = "Fargate capacity provider for the tasks, FARGATE or FARGATE_SPOT"
  type        = string
  default     = "FARGATE"

  validation {
    condition     = contains(["FARGATE", "FARGATE_SPOT"], var.capacity_provider)
    error_message = "capacity_provider must be FARGATE or FARGATE_SPOT."
  }
}
