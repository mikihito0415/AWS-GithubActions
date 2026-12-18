resource "aws_ecs_cluster" "main" {
  name = local.names.ecs_cluster_name
}

resource "aws_cloudwatch_log_group" "app" {
  name              = "/ecs/${local.names.project}"
  retention_in_days = 7
}

# 初回だけ使う仮のタスク定義。
# 以降は CodeBuild が同じファミリーに新しいリビジョンを登録し、CodeDeploy が切り替える。
resource "aws_ecs_task_definition" "app" {
  family                   = local.names.task_family
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 256
  memory                   = 512
  execution_role_arn       = local.base.ecs_task_execution_role_arn
  task_role_arn            = local.base.ecs_task_role_arn

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "X86_64"
  }

  container_definitions = jsonencode([{
    name      = local.names.container_name
    image     = var.placeholder_image
    essential = true
    # 仮イメージで200を返すための起動コマンド(CodeBuild が本番イメージに差し替える際に削除する)
    command = ["python", "-m", "http.server", tostring(local.names.container_port)]
    portMappings = [{
      containerPort = local.names.container_port
      protocol      = "tcp"
    }]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.app.name
        awslogs-region        = var.region
        awslogs-stream-prefix = "app"
      }
    }
  }])

  # 本番イメージのリビジョンを消さないよう、古いリビジョンを登録解除しない
  skip_destroy = true
}

resource "aws_ecs_service" "app" {
  name            = local.names.ecs_service_name
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.app.arn
  desired_count   = 1
  launch_type     = "FARGATE"

  deployment_controller {
    type = "CODE_DEPLOY"
  }

  network_configuration {
    # NAT を使わないため、パブリックサブネットにパブリックIP付きで置く。受信は ALB からだけ
    subnets          = local.base.public_subnet_ids
    security_groups  = [aws_security_group.task.id]
    assign_public_ip = true
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.app["blue"].arn
    container_name   = local.names.container_name
    container_port   = local.names.container_port
  }

  # デプロイ後は CodeDeploy がタスク定義とターゲットグループを入れ替える
  lifecycle {
    ignore_changes = [task_definition, load_balancer]
  }

  depends_on = [aws_lb_listener.http]
}
