output "resource_group_name" {
  description = "Nama Resource Group"
  value       = module.network.resource_group_name
}

output "vnet_id" {
  description = "ID Virtual Network"
  value       = module.network.vnet_id
}

output "app_managed_identity_id" {
  description = "Resource ID User-Assigned Managed Identity"
  value       = module.rbac.app_managed_identity_id
}

output "app_managed_identity_principal_id" {
  description = "Principal ID Managed Identity (untuk RBAC tambahan)"
  value       = module.rbac.app_managed_identity_principal_id
}

output "custom_rbac_role_id" {
  description = "ID Custom RBAC Role Definition"
  value       = module.rbac.custom_role_definition_id
}

output "vm_private_ip" {
  description = "Private IP VM aplikasi"
  value       = azurerm_network_interface.app.private_ip_address
}
