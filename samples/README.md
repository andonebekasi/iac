# Sample Terraform Templates: Infra + IAM/RBAC (AWS, GCP, & Azure)

Direktori ini berisi **template Terraform siap pakai yang modular** untuk **AWS**, **GCP**, dan **Azure**. Setiap template menggabungkan:
1. **Infrastructure Layer (`modules/network` + Compute)** — VPC/VNet, Subnets, Firewall/SG/NSG, dan Private VM.
2. **IAM / RBAC Layer (`modules/iam` atau `modules/rbac`)** — Workload Identity (*least-privilege*), Custom Role/Policy, RBAC Tim Developer (berbasis Group), serta autentikasi CI/CD *keyless* (OIDC / Workload Identity).

---

## 1. Struktur Direktori Terraform

Ketiga cloud mengikuti pola struktur **Root Module + Child Modules** yang konsisten dan standar industri:

```text
samples/
├── README.md                        # Dokumentasi ini
├── aws/                             # Sample AWS (VPC + EC2 + IAM + OIDC)
│   ├── versions.tf                  # Versi Terraform & constraint provider
│   ├── backend.tf                   # Remote state (AWS S3 + Native Lockfile)
│   ├── providers.tf                 # Konfigurasi provider AWS & default_tags
│   ├── variables.tf                 # Deklarasi input variabel + validasi
│   ├── locals.tf                    # Nilai turunan (prefix nama, common tags)
│   ├── main.tf                      # Root orchestrator: memanggil modules/ & EC2
│   ├── outputs.tf                   # Nilai penting yang diekspos setelah apply
│   ├── terraform.tfvars.example     # Contoh isian variabel (copy ke terraform.tfvars)
│   └── modules/
│       ├── network/                 # Child Module Infra: VPC, Subnets, IGW, RT, SG
│       │   ├── main.tf
│       │   ├── variables.tf
│       │   └── outputs.tf
│       └── iam/                     # Child Module IAM: Role, Policy, Instance Profile, Group, OIDC
│           ├── main.tf
│           ├── variables.tf
│           └── outputs.tf
├── gcp/                             # Sample GCP (VPC + Cloud NAT + VM + SA + Custom Role + WIF)
│   ├── versions.tf
│   ├── backend.tf                   # Remote state (GCS native locking)
│   ├── providers.tf
│   ├── variables.tf
│   ├── locals.tf
│   ├── main.tf
│   ├── outputs.tf
│   ├── terraform.tfvars.example
│   └── modules/
│       ├── network/                 # VPC, Private Subnet, Cloud Router/NAT, Firewall IAP
│       └── iam/                     # Service Account, Custom Role, iam_member, GitHub WIF
└── azure/                           # Sample Azure (RG + VNet + NSG + VM + Managed Identity + RBAC)
    ├── versions.tf
    ├── backend.tf                   # Remote state (Azure Blob + Entra ID Auth)
    ├── providers.tf
    ├── variables.tf
    ├── locals.tf
    ├── main.tf
    ├── outputs.tf
    ├── terraform.tfvars.example
    └── modules/
        ├── network/                 # Resource Group, VNet, App/DB Subnets, NSG
        └── rbac/                    # User-Assigned Managed Identity, Custom Role, Role Assignments
```

---

## 2. Penjelasan Fungsi Setiap File & Alur Antar-Module

### Fungsi File di Root Module

| File | Fungsi & Best Practice |
| :--- | :--- |
| `versions.tf` | Mengunci versi minimal Terraform (`>= 1.10.0`) dan versi provider (`~> 5.80`, dll.) agar tidak rusak oleh *breaking change* otomatis. |
| `backend.tf` | Menentukan lokasi penyimpanan **Remote State** (S3 / GCS / Azure Blob) untuk kerja tim & state locking. |
| `providers.tf` | Mengatur region, project/subscription, dan default tags/labels secara terpusat. |
| `variables.tf` | Kontrak input (nama, tipe data, deskripsi, nilai default, dan blok `validation`). |
| `locals.tf` | Ekspresi lokal agar tidak mengulang string/map yang sama (misal `local.name_prefix`, `local.common_tags`). |
| `main.tf` | Titik masuk utama yang menyambungkan `module.network`, `module.iam` / `module.rbac`, dan resource Compute VM. |
| `outputs.tf` | Mengekspos hasil penting (VPC ID, Role ARN, Service Account Email, Private IP) untuk dipakai manusia, script, atau state lain. |
| `terraform.tfvars.example` | Template contoh variabel yang aman di-commit ke Git. Salin menjadi `terraform.tfvars` (yang di-gitignore) sebelum dijalankan. |

### Alur Data Root Module ↔ Child Modules

```text
terraform.tfvars
       │
       ▼
  [ Root Module: main.tf ]
       ├──► module "network" (buat VPC/VNet, Subnet, Firewall)
       │        └── outputs: subnet_id, sg_id, resource_group_id
       │
       ├──► module "iam" / "rbac" (buat Role/SA/Managed Identity & Policy)
       │        └── outputs: instance_profile / service_account_email / managed_identity_id
       │
       └──► Resource Compute VM (menerima output dari network + iam/rbac)
```

> **Kenapa dipisah ke `modules/`?**
> Agar `network` dan `iam`/`rbac` terisolasi, mudah diuji ulang, dan bisa dipakai kembali untuk beberapa environment (`dev`, `staging`, `prod`) cukup dengan mengganti nilai variabel.

---

## 3. Perbandingan Konsep IAM & RBAC di AWS vs GCP vs Azure

| Konsep Keamanan | AWS (`samples/aws/modules/iam`) | GCP (`samples/gcp/modules/iam`) | Azure (`samples/azure/modules/rbac`) |
| :--- | :--- | :--- | :--- |
| **Identitas Workload (Keyless)** | `aws_iam_role` + `aws_iam_instance_profile` dipasang ke EC2 | `google_service_account` dipasang ke Compute Engine VM | `azurerm_user_assigned_identity` dipasang di blok `identity {}` VM |
| **Definisi Izin Custom (Least Privilege)** | `aws_iam_policy` (dokumen JSON via `aws_iam_policy_document`) | `google_project_iam_custom_role` (daftar `permissions`) | `azurerm_role_definition` (`actions` control plane + `data_actions` data plane) |
| **Menempelkan Izin (Binding)** | `aws_iam_role_policy_attachment` | `google_project_iam_member` (**WAJIB pakai `_member`**, bukan `_policy`/`_binding` yang menimpa role lain!) | `azurerm_role_assignment` (menghubungkan `principal_id` + `role` + `scope`) |
| **RBAC Tim Developer (Read-Only)** | `aws_iam_group` + managed policy `ReadOnlyAccess` | `google_project_iam_member` ke `group:devs@...` dengan `roles/viewer` | `azurerm_role_assignment` ke Entra ID Group Object ID dengan built-in `Reader` |
| **Akses Shell Aman (Tanpa Port 22 Publik)** | AWS Systems Manager Session Manager (`AmazonSSMManagedInstanceCore`) | Identity-Aware Proxy / IAP (`roles/iap.tunnelResourceAccessor` + firewall `35.235.240.0/20`) | Azure Bastion / Private VNet (NSG memblokir `Internet` inbound) |
| **CI/CD Keyless (Tanpa Static Key)** | `aws_iam_openid_connect_provider` + `AssumeRoleWithWebIdentity` | `google_iam_workload_identity_pool` + OIDC Provider | Entra ID Federated Credentials (`ARM_USE_OIDC=true`) |

---

## 4. Cara Menjalankan Sample Template

### Persiapan Umum (Berlaku untuk AWS, GCP, & Azure)

1. Masuk ke folder cloud yang ingin dijalankan, misal `samples/aws`:
   ```bash
   cd samples/aws
   ```
2. Salin contoh variabel dan sesuaikan nilainya:
   ```bash
   cp terraform.tfvars.example terraform.tfvars
   ```
3. Sesuaikan nama bucket remote state di `backend.tf` (atau untuk coba lokal sementara, komentari blok `backend` lalu jalankan `terraform init`).

---

### A. Menjalankan Sample AWS

```bash
cd samples/aws
aws sso login --profile dev    # atau aws configure
export AWS_PROFILE=dev

terraform init
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

### B. Menjalankan Sample GCP

```bash
cd samples/gcp
gcloud auth application-default login
gcloud config set project my-gcp-project-id

terraform init
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

### C. Menjalankan Sample Azure

```bash
cd samples/azure
az login
az account set --subscription "<SUBSCRIPTION_ID>"

terraform init
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

### Membersihkan Resource Setelah Latihan

```bash
terraform destroy
```

> **Tips Pengembangan Lebih Lanjut (Production Scale)**:
> Jika proyek sudah membesar, pisahkan state antara **01-network**, **02-iam-rbac**, dan **03-compute** menjadi folder/state terpisah agar *blast radius* kecil dan tim Security/IAM dapat mengontrol perubahan RBAC secara independen dari tim Aplikasi.
