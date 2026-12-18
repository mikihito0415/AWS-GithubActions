data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}
data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  azs = slice(data.aws_availability_zones.available.names, 0, 2)

  # GitHub OIDC の sub(数値ID付きの新形式)
  github_sub_prefix = "repo:${var.github_owner}@${var.github_owner_id}/${var.github_repo}@${var.github_repo_id}"

  # runtime スタックと名前を合わせる(CodeBuild から参照する)
  ecs_cluster_name      = var.project
  ecs_service_name      = var.project
  task_family           = var.project
  container_name        = "app"
  container_port        = 8000
  codedeploy_app_name   = var.project
  codedeploy_group_name = "${var.project}-dev"
}
