variable "subscription_id" {
  description = "Azure Subscription ID target"
  type        = string
}

variable "project_name" {
  description = "Nama proyek untuk prefix penamaan resource"
  type        = string
  default     = "demo-app"
}

variable "environment" {
  description = "Nama environment (dev, staging, prod)"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment harus salah satu dari: dev, staging, prod."
  }
}

variable "location" {
  description = "Azure Region target"
  type        = string
  default     = "southeastasia"
}

variable "vnet_address_space" {
  description = "Address space untuk Virtual Network"
  type        = list(string)
  default     = ["10.30.0.0/16"]
}

variable "app_subnet_prefix" {
  description = "CIDR subnet aplikasi"
  type        = string
  default     = "10.30.1.0/24"
}

variable "db_subnet_prefix" {
  description = "CIDR subnet database"
  type        = string
  default     = "10.30.2.0/24"
}

variable "developer_group_object_id" {
  description = "Object ID Entra ID (Azure AD) Group tim developer untuk akses Reader (kosongkan jika belum dibuat)"
  type        = string
  default     = ""
}

variable "vm_size" {
  description = "Ukuran VM Azure"
  type        = string
  default     = "Standard_B1s"
}

variable "ssh_public_key" {
  description = "SSH public key untuk login admin VM Linux"
  type        = string
}
