variable "name" {
  description = "Name prefix for page checker resources"
  type        = string
}

variable "vpc_id" {
  description = "VPC where the checker runs"
  type        = string
}

variable "subnet_ids" {
  description = "Private subnets for the checker, with internet access through NAT"
  type        = list(string)
}

variable "layer_source_dir" {
  description = "Directory with the built requests layer"
  type        = string
}

variable "function_source_file" {
  description = "Path to the Lambda handler"
  type        = string
}

variable "sites" {
  description = "Endpoints to check, keyed by a short name used in resource names"
  type        = map(string)
}

variable "check_rate" {
  description = "How often each endpoint is checked"
  type        = string
  default     = "rate(5 minutes)"
}

variable "log_retention_days" {
  description = "How long to keep checker logs"
  type        = number
  default     = 14
}

variable "alert_email" {
  description = "Email address for checker notifications"
  type        = string
}
