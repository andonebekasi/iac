output "app_role_arn" {
  value = aws_iam_role.app.arn
}

output "app_instance_profile_name" {
  value = aws_iam_instance_profile.app.name
}

output "readonly_group_name" {
  value = aws_iam_group.readonly_developers.name
}

output "github_oidc_role_arn" {
  value = var.enable_github_oidc ? aws_iam_role.github_deployer[0].arn : null
}
