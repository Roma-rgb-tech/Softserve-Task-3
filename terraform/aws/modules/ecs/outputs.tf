output "cluster_name" {
  value = aws_ecs_cluster_capacity_providers.this.cluster_name
}

output "namespace_id" {
  value = aws_service_discovery_private_dns_namespace.this.id
}

output "namespace_name" {
  value = aws_service_discovery_private_dns_namespace.this.name
}

output "repository_urls" {
  value = { for name, repo in data.aws_ecr_repository.this : name => repo.repository_url }
}

output "log_group_names" {
  value = { for name, group in aws_cloudwatch_log_group.this : name => group.name }
}

output "execution_role_arns" {
  value = { for name, role in aws_iam_role.execution : name => role.arn }
}

output "execution_role_names" {
  value = { for name, role in aws_iam_role.execution : name => role.name }
}

output "task_role_arns" {
  value = { for name, role in aws_iam_role.task : name => role.arn }
}

output "task_role_names" {
  value = { for name, role in aws_iam_role.task : name => role.name }
}
