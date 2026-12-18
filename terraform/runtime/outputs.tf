output "alb_dns_name" {
  description = "CloudShell から curl する宛先"
  value       = aws_lb.app.dns_name
}

output "cloudshell_security_group_id" {
  description = "CloudShell の VPC 環境に付けるセキュリティグループ"
  value       = aws_security_group.cloudshell.id
}

output "cloudshell_subnet_ids" {
  description = "CloudShell の VPC 環境を作るサブネット(プライベート)"
  value       = local.base.private_subnet_ids
}
