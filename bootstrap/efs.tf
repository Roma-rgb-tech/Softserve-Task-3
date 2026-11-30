resource "aws_efs_file_system" "monitoring" {
  creation_token = "llm-monitoring"
  encrypted      = true

  tags = {
    Name = "llm-monitoring-efs"
  }
}

resource "aws_efs_backup_policy" "monitoring" {
  file_system_id = aws_efs_file_system.monitoring.id

  backup_policy {
    status = "ENABLED"
  }
}
