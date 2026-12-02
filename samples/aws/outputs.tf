output "vpc_id" {
  description = "ID VPC yang dibuat"
  value       = module.network.vpc_id
}

output "public_subnet_ids" {
  description = "Daftar ID public subnet"
  value       = module.network.public_subnet_ids
}

output "private_subnet_ids" {
  description = "Daftar ID private subnet"
  value       = module.network.private_subnet_ids
}

output "app_iam_role_arn" {
  description = "ARN IAM Role aplikasi"
  value       = module.iam.app_role_arn
}

output "github_oidc_role_arn" {
  description = "ARN IAM Role untuk GitHub Actions OIDC"
  value       = module.iam.github_oidc_role_arn
}

output "app_instance_id" {
  description = "Instance ID EC2 aplikasi"
  value       = aws_instance.app.id
}
