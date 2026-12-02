# ==============================================================================
# Root Module GCP: Menggabungkan Module Network (Infra), Module IAM, & Compute
# ==============================================================================

# 1. Infrastructure Layer (VPC, Private Subnet, Cloud NAT, Firewall IAP & Internal)
module "network" {
  source = "./modules/network"

  name_prefix = local.name_prefix
  region      = var.region
  subnet_cidr = var.subnet_cidr
}

# 2. IAM / RBAC Layer (App Service Account, Custom Role, Group Binding, WIF OIDC)
module "iam" {
  source = "./modules/iam"

  project_id            = var.project_id
  name_prefix           = local.name_prefix
  developer_group_email = var.developer_group_email
  github_repo           = var.github_repo
}

# 3. Compute Layer (Private VM tanpa Public IP, pakai Service Account Least-Privilege)
resource "google_compute_instance" "app" {
  name         = "${local.name_prefix}-vm"
  machine_type = var.machine_type
  zone         = var.zone
  tags         = ["app-server"]

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
      size  = 20
      type  = "pd-balanced"
    }
  }

  # Private VM (akses SSH aman via Identity-Aware Proxy / IAP, outbound via Cloud NAT)
  network_interface {
    subnetwork = module.network.subnet_id
  }

  service_account {
    email  = module.iam.app_service_account_email
    scopes = ["https://www.googleapis.com/auth/cloud-platform"]
  }

  shielded_instance_config {
    enable_secure_boot          = true
    enable_vtpm                 = true
    enable_integrity_monitoring = true
  }
}
