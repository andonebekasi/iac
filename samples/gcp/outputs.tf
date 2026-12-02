output "vpc_id" {
  description = "ID VPC Network"
  value       = module.network.vpc_id
}

output "subnet_id" {
  description = "ID Private Subnetwork"
  value       = module.network.subnet_id
}

output "app_service_account_email" {
  description = "Email Service Account workload aplikasi"
  value       = module.iam.app_service_account_email
}

output "custom_role_id" {
  description = "ID Custom IAM Role aplikasi"
  value       = module.iam.custom_role_id
}

output "wif_provider_name" {
  description = "Resource name Workload Identity Provider untuk GitHub Actions"
  value       = module.iam.wif_provider_name
}

output "vm_internal_ip" {
  description = "Internal IP dari VM aplikasi"
  value       = google_compute_instance.app.network_interface[0].network_ip
}
