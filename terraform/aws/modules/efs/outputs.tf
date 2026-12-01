output "file_system_id" {
  value = data.aws_efs_file_system.this.id
}

output "file_system_arn" {
  value = data.aws_efs_file_system.this.arn
}

output "security_group_id" {
  value = aws_security_group.this.id
}

output "access_point_ids" {
  value = { for name, ap in aws_efs_access_point.this : name => ap.id }
}

output "access_point_arns" {
  value = { for name, ap in aws_efs_access_point.this : name => ap.arn }
}
