variable "project_id" {
  description = "GCP Project ID target"
  type        = string
}

variable "project_name" {
  description = "Nama aplikasi untuk prefix resource"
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

variable "region" {
  description = "GCP region"
  type        = string
  default     = "asia-southeast2" # Jakarta
}

variable "zone" {
  description = "GCP zone"
  type        = string
  default     = "asia-southeast2-a"
}

variable "subnet_cidr" {
  description = "CIDR untuk private subnet aplikasi"
  type        = string
  default     = "10.20.1.0/24"
}

variable "developer_group_email" {
  description = "Email Google Group tim developer untuk akses Viewer (read-only)"
  type        = string
  default     = "devs@example.com"
}

variable "github_repo" {
  description = "Repository GitHub untuk Workload Identity Federation (format: org/repo)"
  type        = string
  default     = "myorg/my-infra-repo"
}

variable "machine_type" {
  description = "Tipe mesin Compute Engine"
  type        = string
  default     = "e2-micro"
}
