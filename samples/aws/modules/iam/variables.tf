variable "name_prefix" {
  type = string
}

variable "app_bucket_arn" {
  type = string
}

variable "github_repo" {
  type = string
}

variable "enable_github_oidc" {
  type    = bool
  default = true
}
