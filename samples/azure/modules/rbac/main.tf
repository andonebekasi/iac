# ==============================================================================
# 1. User-Assigned Managed Identity untuk Workload Aplikasi (Keyless Auth)
# ==============================================================================

resource "azurerm_user_assigned_identity" "app" {
  name                = "id-${var.name_prefix}-app"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags
}

# ==============================================================================
# 2. Custom RBAC Role Definition (Least-Privilege di Scope Resource Group)
# ==============================================================================

resource "azurerm_role_definition" "app_custom" {
  name        = "App-LeastPrivilege-${var.name_prefix}"
  scope       = var.resource_group_id
  description = "Custom RBAC role terbatas: hanya baca metadata storage, tulis metrics, & baca blob"

  permissions {
    actions = [
      "Microsoft.Storage/storageAccounts/read",
      "Microsoft.Insights/metrics/read",
    ]
    not_actions = []

    data_actions = [
      "Microsoft.Storage/storageAccounts/blobServices/containers/blobs/read",
      "Microsoft.Storage/storageAccounts/blobServices/containers/blobs/write",
    ]
    not_data_actions = []
  }

  assignable_scopes = [
    var.resource_group_id,
  ]
}

# Pasangkan Custom Role ke Managed Identity Aplikasi
resource "azurerm_role_assignment" "app_custom_role" {
  scope              = var.resource_group_id
  role_definition_id = azurerm_role_definition.app_custom.role_definition_resource_id
  principal_id       = azurerm_user_assigned_identity.app.principal_id
}

# Pasangkan Built-in Role tambahan (misal baca secret dari Key Vault di dalam RG)
resource "azurerm_role_assignment" "app_kv_secrets_user" {
  scope                = var.resource_group_id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.app.principal_id
}

# ==============================================================================
# 3. RBAC Tim Developer (Assign Built-in Reader ke Entra ID Group)
# ==============================================================================

resource "azurerm_role_assignment" "developer_reader" {
  count = var.developer_group_object_id != "" ? 1 : 0

  scope                = var.resource_group_id
  role_definition_name = "Reader"
  principal_id         = var.developer_group_object_id
}
