output "urls" {
  value = { for name, record in aws_route53_record.this : name => "https://${record.fqdn}" }
}

output "target_group_arns" {
  value = { for name, rule in aws_lb_listener_rule.this : name => rule.action[0].target_group_arn }
}
