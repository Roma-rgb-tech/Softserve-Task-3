variable "environment" {
  description = "Environment name used as a prefix for resource names"
  type        = string
}

variable "vpc_id" {
  description = "VPC where the service discovery namespace is created"
  type        = string
}

variable "services" {
  description = "Services that get their own log group, execution role and task role"
  type        = list(string)
}

variable "namespace" {
  description = "Private DNS namespace for service discovery"
  type        = string
  default     = "llm.local"
}

variable "log_retention_days" {
  description = "How long container logs are kept"
  type        = number
  default     = 14
}

variable "exec_services" {
  description = "Services whose task roles may open ECS Exec sessions"
  type        = list(string)
  default     = []
}
