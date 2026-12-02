# Remote State Backend di AWS S3 dengan Native Lockfile (Terraform >= 1.10)
# Jalankan: terraform init -backend-config="bucket=..." atau uncomment nilai di bawah.
terraform {
  backend "s3" {
    bucket       = "CHANGE-ME-mycompany-tfstate-aws"
    key          = "samples/aws/infra-iam/terraform.tfstate"
    region       = "ap-southeast-1"
    encrypt      = true
    use_lockfile = true
  }
}
