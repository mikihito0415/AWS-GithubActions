# 検証のときだけ作るスタック: ALB、ECS サービス、CodeDeploy。
# 時間課金のリソースをここに集め、検証が終わったら destroy する。

data "terraform_remote_state" "base" {
  backend = "s3"
  config = {
    bucket = var.tf_state_bucket
    key    = "base/terraform.tfstate"
    region = var.region
  }
}

locals {
  base  = data.terraform_remote_state.base.outputs
  names = local.base.names
}

data "aws_vpc" "main" {
  id = local.base.vpc_id
}
