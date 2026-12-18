# CloudShell の VPC 環境に付けるセキュリティグループ(結合確認の送信元)
resource "aws_security_group" "cloudshell" {
  name        = "${local.names.project}-cloudshell"
  description = "CloudShell VPC environment for integration check"
  vpc_id      = local.base.vpc_id

  egress {
    description = "all outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "alb" {
  name        = "${local.names.project}-alb"
  description = "internal ALB"
  vpc_id      = local.base.vpc_id

  ingress {
    description     = "HTTP from CloudShell"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.cloudshell.id]
  }

  egress {
    description = "to tasks in VPC"
    from_port   = local.names.container_port
    to_port     = local.names.container_port
    protocol    = "tcp"
    cidr_blocks = [data.aws_vpc.main.cidr_block]
  }
}

resource "aws_security_group" "task" {
  name        = "${local.names.project}-task"
  description = "ECS tasks"
  vpc_id      = local.base.vpc_id

  ingress {
    description     = "app port from ALB"
    from_port       = local.names.container_port
    to_port         = local.names.container_port
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  egress {
    description = "pull images from ECR and send logs"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
