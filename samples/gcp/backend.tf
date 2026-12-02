# Remote State Backend di Google Cloud Storage (Native Locking otomatis)
terraform {
  backend "gcs" {
    bucket = "CHANGE-ME-mycompany-tfstate-gcp"
    prefix = "samples/gcp/infra-iam"
  }
}
