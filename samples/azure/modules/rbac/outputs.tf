output "app_managed_identity_id" {
  value = azurerm_user_assigned_identity.app.id
}

output "app_managed_identity_principal_id" {
  value = azurerm_user_assigned_identity.app.principal_id
}

output "app_managed_identity_client_id" {
  value = azurerm_user_assigned_identity.app.client_id
}

output "custom_role_definition_id" {
  value = azurerm_role_definition.app_custom.role_definition_resource_id
}
