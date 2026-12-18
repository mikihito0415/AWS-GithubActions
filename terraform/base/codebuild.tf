# GitHub Actions から起動され、タスク定義の登録と CodeDeploy のデプロイ作成・待機を行う。
# ソースは持たない(NO_SOURCE)。buildspec は Terraform で管理し、AWS から GitHub への接続を不要にする。

resource "aws_cloudwatch_log_group" "codebuild" {
  name              = "/codebuild/${var.project}-deploy"
  retention_in_days = 14
}

resource "aws_iam_role" "codebuild" {
  name = "${var.project}-codebuild-deploy"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "codebuild.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "codebuild" {
  name = "deploy"
  role = aws_iam_role.codebuild.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "Logs"
        Effect   = "Allow"
        Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = "${aws_cloudwatch_log_group.codebuild.arn}:*"
      },
      {
        Sid    = "TaskDefinition"
        Effect = "Allow"
        # タスク定義の Describe/Register はリソースで絞れない
        Action   = ["ecs:DescribeTaskDefinition", "ecs:RegisterTaskDefinition"]
        Resource = "*"
      },
      {
        Sid      = "PassTaskRoles"
        Effect   = "Allow"
        Action   = "iam:PassRole"
        Resource = [aws_iam_role.ecs_task_execution.arn, aws_iam_role.ecs_task.arn]
        Condition = {
          StringEquals = { "iam:PassedToService" = "ecs-tasks.amazonaws.com" }
        }
      },
      {
        Sid    = "CodeDeploy"
        Effect = "Allow"
        Action = [
          "codedeploy:CreateDeployment",
          "codedeploy:GetDeployment",
          "codedeploy:GetApplicationRevision",
          "codedeploy:RegisterApplicationRevision",
        ]
        Resource = [
          "arn:${data.aws_partition.current.partition}:codedeploy:${var.region}:${data.aws_caller_identity.current.account_id}:application:${local.codedeploy_app_name}",
          "arn:${data.aws_partition.current.partition}:codedeploy:${var.region}:${data.aws_caller_identity.current.account_id}:deploymentgroup:${local.codedeploy_app_name}/${local.codedeploy_group_name}",
        ]
      },
      {
        Sid      = "CodeDeployConfig"
        Effect   = "Allow"
        Action   = "codedeploy:GetDeploymentConfig"
        Resource = "arn:${data.aws_partition.current.partition}:codedeploy:${var.region}:${data.aws_caller_identity.current.account_id}:deploymentconfig:*"
      }
    ]
  })
}

resource "aws_codebuild_project" "deploy" {
  name          = "${var.project}-deploy"
  description   = "GitHub Actions から起動され、ECS へ CodeDeploy の Blue/Green デプロイを行う"
  service_role  = aws_iam_role.codebuild.arn
  build_timeout = 40

  source {
    type      = "NO_SOURCE"
    buildspec = file("${path.module}/buildspec-deploy.yml")
  }

  artifacts {
    type = "NO_ARTIFACTS"
  }

  environment {
    compute_type = "BUILD_GENERAL1_SMALL"
    image        = "aws/codebuild/amazonlinux-x86_64-standard:5.0"
    type         = "LINUX_CONTAINER"

    environment_variable {
      name  = "TASK_FAMILY"
      value = local.task_family
    }
    environment_variable {
      name  = "CONTAINER_NAME"
      value = local.container_name
    }
    environment_variable {
      name  = "CONTAINER_PORT"
      value = tostring(local.container_port)
    }
    environment_variable {
      name  = "CODEDEPLOY_APP"
      value = local.codedeploy_app_name
    }
    environment_variable {
      name  = "CODEDEPLOY_GROUP"
      value = local.codedeploy_group_name
    }
  }

  logs_config {
    cloudwatch_logs {
      group_name = aws_cloudwatch_log_group.codebuild.name
    }
  }
}
