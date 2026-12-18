# GitHub Actions のジョブごとに分けた OIDC ロール。
# OIDC プロバイダ自体は bootstrap(CloudFormation)で作成済み。

data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
}

locals {
  github_roles = {
    # main への push で動くイメージ作成ジョブ(environment なし)
    "gha-ecr-push" = "${local.github_sub_prefix}:ref:refs/heads/main"
    # dev 環境のデプロイジョブ
    "gha-codebuild-start" = "${local.github_sub_prefix}:environment:dev"
    # release 環境(承認後)の昇格ジョブ
    "gha-ecr-promote" = "${local.github_sub_prefix}:environment:release"
  }
}

data "aws_iam_policy_document" "github_trust" {
  for_each = local.github_roles

  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [data.aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = [each.value]
    }
  }
}

resource "aws_iam_role" "github" {
  for_each = local.github_roles

  name                 = each.key
  assume_role_policy   = data.aws_iam_policy_document.github_trust[each.key].json
  max_session_duration = 3600
}

# --- gha-ecr-push: ECR へのイメージ push ---
resource "aws_iam_role_policy" "ecr_push" {
  name = "ecr-push"
  role = aws_iam_role.github["gha-ecr-push"].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken"
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:BatchGetImage",
          "ecr:CompleteLayerUpload",
          "ecr:GetDownloadUrlForLayer",
          "ecr:InitiateLayerUpload",
          "ecr:PutImage",
          "ecr:UploadLayerPart",
        ]
        Resource = aws_ecr_repository.app.arn
      }
    ]
  })
}

# --- gha-codebuild-start: CodeBuild の起動とログ取得 ---
resource "aws_iam_role_policy" "codebuild_start" {
  name = "codebuild-start"
  role = aws_iam_role.github["gha-codebuild-start"].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["codebuild:StartBuild", "codebuild:BatchGetBuilds"]
        Resource = aws_codebuild_project.deploy.arn
      },
      {
        Effect   = "Allow"
        Action   = "logs:GetLogEvents"
        Resource = "${aws_cloudwatch_log_group.codebuild.arn}:*"
      },
      {
        # ジョブのサマリーに結合確認用の ALB の DNS 名を出すため
        Effect   = "Allow"
        Action   = "elasticloadbalancing:DescribeLoadBalancers"
        Resource = "*"
      }
    ]
  })
}

# --- gha-ecr-promote: 同じイメージへのリリースタグ追加 ---
resource "aws_iam_role_policy" "ecr_promote" {
  name = "ecr-promote"
  role = aws_iam_role.github["gha-ecr-promote"].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["ecr:BatchGetImage", "ecr:DescribeImages", "ecr:PutImage"]
      Resource = aws_ecr_repository.app.arn
    }]
  })
}
