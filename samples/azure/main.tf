# ==============================================================================
# Root Module Azure: Menggabungkan Module Network (Infra), Module RBAC, & VM
# ==============================================================================

# 1. Infrastructure Layer (Resource Group, VNet, Subnets, NSG)
module "network" {
  source = "./modules/network"

  name_prefix        = local.name_prefix
  location           = var.location
  vnet_address_space = var.vnet_address_space
  app_subnet_prefix  = var.app_subnet_prefix
  db_subnet_prefix   = var.db_subnet_prefix
  tags               = local.common_tags
}

# 2. RBAC / IAM Layer (User-Assigned Managed Identity, Custom Role, Role Assignments)
module "rbac" {
  source = "./modules/rbac"

  name_prefix               = local.name_prefix
  location                  = var.location
  resource_group_id         = module.network.resource_group_id
  resource_group_name       = module.network.resource_group_name
  developer_group_object_id = var.developer_group_object_id
  tags                      = local.common_tags
}

# 3. Compute Layer (Private Linux VM menempel ke Subnet + User-Assigned Managed Identity)
resource "azurerm_network_interface" "app" {
  name                = "nic-${local.name_prefix}-app"
  location            = var.location
  resource_group_name = module.network.resource_group_name
  tags                = local.common_tags

  ip_configuration {
    name                          = "internal"
    subnet_id                     = module.network.app_subnet_id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_linux_virtual_machine" "app" {
  name                            = "vm-${local.name_prefix}-app"
  resource_group_name             = module.network.resource_group_name
  location                        = var.location
  size                            = var.vm_size
  admin_username                  = "azureuser"
  disable_password_authentication = true
  network_interface_ids           = [azurerm_network_interface.app.id]
  tags                            = local.common_tags

  # Pasangkan Managed Identity (tanpa perlu simpan client secret di dalam VM!)
  identity {
    type         = "UserAssigned"
    identity_ids = [module.rbac.app_managed_identity_id]
  }

  admin_ssh_key {
    username   = "azureuser"
    public_key = var.ssh_public_key
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }
}
