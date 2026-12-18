resource "aws_lb" "app" {
  name               = local.names.project
  internal           = true
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = local.base.private_subnet_ids
}

# CodeDeploy の Blue/Green には2つのターゲットグループが必要
resource "aws_lb_target_group" "app" {
  for_each = toset(["blue", "green"])

  name                 = "${local.names.project}-${each.key}"
  port                 = local.names.container_port
  protocol             = "HTTP"
  target_type          = "ip"
  vpc_id               = local.base.vpc_id
  deregistration_delay = 10

  health_check {
    path                = "/"
    matcher             = "200"
    interval            = 15
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.app.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app["blue"].arn
  }

  # CodeDeploy が切り替えるので Terraform は追従しない
  lifecycle {
    ignore_changes = [default_action]
  }
}
