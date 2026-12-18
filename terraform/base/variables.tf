variable "region" {
  type    = string
  default = "ap-northeast-1"
}

variable "project" {
  type    = string
  default = "sample-app"
}

variable "github_owner" {
  type        = string
  description = "GitHubのユーザー名または組織名"
}

variable "github_owner_id" {
  type        = string
  description = "所有者の数値ID。2026年7月15日以降に作ったリポジトリのOIDCトークンでは sub に含まれる"
}

variable "github_repo" {
  type        = string
  description = "リポジトリ名"
}

variable "github_repo_id" {
  type        = string
  description = "リポジトリの数値ID"
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}
