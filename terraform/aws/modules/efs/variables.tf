variable "environment" {
  description = "Environment name used as a prefix for resource names"
  type        = string
}

variable "vpc_id" {
  description = "VPC where the file system security group is created"
  type        = string
}

variable "subnet_ids" {
  description = "Private subnets that get a mount target"
  type        = list(string)
}

variable "access_points" {
  description = "Per-service access points with root path and posix owner"
  type = map(object({
    path = string
    uid  = number
    gid  = number
  }))
}

variable "creation_token" {
  description = "Creation token of the file system managed in bootstrap"
  type        = string
  default     = "llm-monitoring"
}
