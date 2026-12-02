# ==============================================================================
# 1. Service Account & Custom IAM Role (Least Privilege) untuk Aplikasi
# ==============================================================================

resource "google_service_account" "app" {
  account_id   = "${var.name_prefix}-app-sa"
  display_name = "Service Account Workload ${var.name_prefix}"
  description  = "Least-privilege SA untuk VM aplikasi"
}

# Custom Role hanya dengan permission yang benar-benar diperlukan
resource "google_project_iam_custom_role" "app_custom" {
  project     = var.project_id
  role_id     = replace("${var.name_prefix}_app_role", "-", "_")
  title       = "App Least Privilege (${var.name_prefix})"
  description = "Custom role terbatas untuk baca objek GCS & akses Secret Manager"
  permissions = [
    "storage.objects.get",
    "storage.objects.list",
    "secretmanager.versions.access",
    "logging.logEntries.create",
    "monitoring.timeSeries.create",
  ]
}

# PENTING: Selalu gunakan google_project_iam_member (additive/non-authoritative)!
# Hindari google_project_iam_policy / google_project_iam_binding yang bisa menimpa role user lain.
resource "google_project_iam_member" "app_custom_binding" {
  project = var.project_id
  role    = google_project_iam_custom_role.app_custom.name
  member  = "serviceAccount:${google_service_account.app.email}"
}

# ==============================================================================
# 2. RBAC Tim Developer (Berbasis Google Group — Read-Only + IAP Tunnel)
# ==============================================================================

locals {
  developer_roles = toset([
    "roles/viewer",
    "roles/iap.tunnelResourceAccessor", # Izinkan SSH lewat IAP tanpa Public IP
  ])
}

resource "google_project_iam_member" "developer_group" {
  for_each = local.developer_roles

  project = var.project_id
  role    = each.value
  member  = "group:${var.developer_group_email}"
}

# ==============================================================================
# 3. Workload Identity Federation (WIF) untuk GitHub Actions (Tanpa JSON Key!)
# ==============================================================================

resource "google_service_account" "ci_deployer" {
  account_id   = "${var.name_prefix}-ci-sa"
  display_name = "CI/CD Deployer (${var.name_prefix})"
}

resource "google_iam_workload_identity_pool" "github" {
  workload_identity_pool_id = "${var.name_prefix}-gh-pool"
  display_name              = "GitHub Actions Pool"
  description               = "Pool OIDC untuk autentikasi keyless GitHub Actions"
}

resource "google_iam_workload_identity_pool_provider" "github" {
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github-oidc"
  display_name                       = "GitHub OIDC Provider"

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }

  attribute_mapping = {
    "google.subject"       = "assertion.sub"
    "attribute.repository" = "assertion.repository"
    "attribute.ref"        = "assertion.ref"
  }

  # Batasi hanya repository tertentu yang dapat menukar OIDC token
  attribute_condition = "assertion.repository == '${var.github_repo}'"
}

resource "google_service_account_iam_member" "github_wif_binding" {
  service_account_id = google_service_account.ci_deployer.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.repository/${var.github_repo}"
}
