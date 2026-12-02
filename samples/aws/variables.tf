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

variable "aws_region" {
  description = "AWS region target"
  type        = string
  default     = "ap-southeast-1"
}

variable "vpc_cidr" {
  description = "CIDR block untuk VPC"
  type        = string
  default     = "10.10.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "Daftar CIDR public subnet (minimal 2 AZ)"
  type        = list(string)
  default     = ["10.10.1.0/24", "10.10.2.0/24"]
}

variable "private_subnet_cidrs" {
  description = "Daftar CIDR private subnet (minimal 2 AZ)"
  type        = list(string)
  default     = ["10.10.11.0/24", "10.10.12.0/24"]
}

variable "app_bucket_arn" {
  description = "ARN S3 bucket yang boleh diakses oleh IAM Role aplikasi (least-privilege)"
  type        = string
  default     = "arn:aws:s3:::demo-app-assets-dev"
}

variable "github_repo" {
  description = "Repository GitHub yang diizinkan assume role via OIDC (format: org/repo)"
  type        = string
  default     = "myorg/my-infra-repo"
}

variable "enable_github_oidc" {
  description = "Aktifkan pembuatan IAM OIDC Provider & Role untuk GitHub Actions"
  type        = bool
  default     = true
}

variable "instance_type" {
  description = "Tipe EC2 instance contoh"
  type        = string
  default     = "t3.micro"
}
