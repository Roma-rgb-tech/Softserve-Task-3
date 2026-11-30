resource "aws_efs_file_system" "this" {
  creation_token = "${var.environment}-monitoring"
  encrypted      = true

  tags = {
    Name = "${var.environment}-monitoring-efs"
  }
}

resource "aws_efs_backup_policy" "this" {
  file_system_id = aws_efs_file_system.this.id

  backup_policy {
    status = "ENABLED"
  }
}

resource "aws_security_group" "this" {
  name        = "${var.environment}-efs-sg"
  description = "NFS access to the monitoring file system, ingress is added by each service"
  vpc_id      = var.vpc_id

  tags = {
    Name = "${var.environment}-efs-sg"
  }
}

resource "aws_efs_mount_target" "this" {
  count           = length(var.subnet_ids)
  file_system_id  = aws_efs_file_system.this.id
  subnet_id       = var.subnet_ids[count.index]
  security_groups = [aws_security_group.this.id]
}

resource "aws_efs_access_point" "this" {
  for_each       = var.access_points
  file_system_id = aws_efs_file_system.this.id

  posix_user {
    uid = each.value.uid
    gid = each.value.gid
  }

  root_directory {
    path = each.value.path

    creation_info {
      owner_uid   = each.value.uid
      owner_gid   = each.value.gid
      permissions = "0755"
    }
  }

  tags = {
    Name = "${var.environment}-${each.key}-ap"
  }
}
