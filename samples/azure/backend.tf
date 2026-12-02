# Remote State Backend di Azure Blob Storage (Native Blob Lease Locking + Entra ID Auth)
terraform {
  backend "azurerm" {
    resource_group_name  = "rg-tfstate-prod"
    storage_account_name = "stmycompanytfstate"
    container_name       = "tfstate"
    key                  = "samples/azure/infra-rbac.tfstate"
    use_azuread_auth     = true
  }
}
