output "app_service_account_email" {
  value = google_service_account.app.email
}

output "ci_service_account_email" {
  value = google_service_account.ci_deployer.email
}

output "custom_role_id" {
  value = google_project_iam_custom_role.app_custom.id
}

output "wif_provider_name" {
  value = google_iam_workload_identity_pool_provider.github.name
}
