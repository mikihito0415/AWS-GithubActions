output "vpc_id" {
  value = aws_vpc.main.id
}

output "public_subnet_ids" {
  value = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  value = aws_subnet.private[*].id
}

output "ecr_repository_url" {
  value = aws_ecr_repository.app.repository_url
}

output "ecs_task_execution_role_arn" {
  value = aws_iam_role.ecs_task_execution.arn
}

output "ecs_task_role_arn" {
  value = aws_iam_role.ecs_task.arn
}

output "codedeploy_role_arn" {
  value = aws_iam_role.codedeploy.arn
}

output "codebuild_project_name" {
  value = aws_codebuild_project.deploy.name
}

output "github_role_arns" {
  value = { for k, r in aws_iam_role.github : k => r.arn }
}

# runtime スタックと共有する名前
output "names" {
  value = {
    project               = var.project
    ecs_cluster_name      = local.ecs_cluster_name
    ecs_service_name      = local.ecs_service_name
    task_family           = local.task_family
    container_name        = local.container_name
    container_port        = local.container_port
    codedeploy_app_name   = local.codedeploy_app_name
    codedeploy_group_name = local.codedeploy_group_name
  }
}
