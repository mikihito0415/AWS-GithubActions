variable "region" {
  type    = string
  default = "ap-northeast-1"
}

variable "tf_state_bucket" {
  type        = string
  description = "base スタックの tfstate を読むためのバケット名"
}

variable "placeholder_image" {
  type        = string
  description = "初回作成時にサービスを起動するための仮イメージ。以降のイメージは CodeDeploy が差し替える"
  default     = "public.ecr.aws/docker/library/python:3.13-slim"
}
