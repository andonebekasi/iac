# Sample Templates: Provisioning IaC (Terraform & CloudFormation) + Configuration Management (Ansible)

Direktori ini berisi **template siap pakai yang modular** untuk seluruh siklus hidup infrastruktur:
1. **Infrastructure Provisioning (Day-0/1 — Stateful)**:
   - **Terraform (`aws/`, `gcp/`, `azure/`)** — menggabungkan **Infrastructure Layer** (`modules/network` + Compute: VPC/VNet, Subnets, Firewall/SG/NSG, Private VM) dan **IAM / RBAC Layer** (`modules/iam` atau `modules/rbac`: Workload Identity *least-privilege*, Custom Role/Policy, RBAC Tim Developer, serta CI/CD *keyless* OIDC/WIF).
   - **AWS CloudFormation (`aws-cloudformation/`)** — arsitektur **Nested Stacks** modular (`01-network.yaml`, `02-iam.yaml`, `03-compute.yaml`) dengan parameter `dev`/`prod`.
2. **Configuration Management & Day-2 Operations (Day-1/2 — Agentless & Idempotent)**:
   - **Ansible (`ansible/`)** — konfigurasi isi OS & aplikasi di dalam VM hasil provisioning (OS hardening SSH/sysctl/UFW/Fail2ban, Nginx reverse proxy + security headers, Ansible Vault, Dynamic Inventory AWS EC2, serta rutin OS patching dengan rolling reboot terkontrol).

---

## 1. Struktur Direktori `samples/`

Seluruh sample mengikuti pola struktur modular standar industri agar mudah dipelihara lintas environment (`dev`/`prod`):

```text
samples/
├── README.md                        # Dokumentasi ini
├── aws/                             # Terraform AWS (VPC + EC2 + IAM + OIDC)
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
├── gcp/                             # Terraform GCP (VPC + Cloud NAT + VM + SA + Custom Role + WIF)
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
├── azure/                           # Terraform Azure (RG + VNet + NSG + VM + Managed Identity + RBAC)
│   ├── versions.tf
│   ├── backend.tf                   # Remote state (Azure Blob + Entra ID Auth)
│   ├── providers.tf
│   ├── variables.tf
│   ├── locals.tf
│   ├── main.tf
│   ├── outputs.tf
│   ├── terraform.tfvars.example
│   └── modules/
│       ├── network/                 # Resource Group, VNet, App/DB Subnets, NSG
│       └── rbac/                    # User-Assigned Managed Identity, Custom Role, Role Assignments
├── aws-cloudformation/              # AWS CloudFormation Modular (Nested Stacks)
│   ├── README.md                    # Panduan detail CloudFormation sample
│   ├── root-stack.yaml              # Root Orchestrator
│   ├── parameters/                  # Parameter terpisah per environment (dev.json, prod.json)
│   └── nested-stacks/               # 01-network.yaml, 02-iam.yaml, 03-compute.yaml
└── ansible/                         # Ansible Modular (Configuration Management & Day-2 Ops)
    ├── README.md                    # Panduan detail Ansible sample
    ├── ansible.cfg                  # Konfigurasi default Ansible (SSH pipelining, forks, roles_path)
    ├── collections/requirements.yml # Daftar koleksi Galaxy (community.general, ansible.posix, amazon.aws)
    ├── inventory/                   # Inventory statis dev/prod, group_vars, vault.yml.example, & Dynamic AWS EC2
    ├── playbooks/                   # site.yml (master), hardening.yml, & patching.yml
    └── roles/                       # Reusable roles: os_hardening & nginx_app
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

---

## 5. Sample AWS CloudFormation (`samples/aws-cloudformation/`)

Untuk tim yang menggunakan ekosistem native AWS tanpa mengelola remote state Terraform secara manual, lihat panduan lengkap di [samples/aws-cloudformation/README.md](aws-cloudformation/README.md).

- **Arsitektur**: **Nested Stacks** (`root-stack.yaml` memanggil `01-network.yaml`, `02-iam.yaml`, dan `03-compute.yaml`) dengan pemisahan parameter `parameters/dev.json` dan `parameters/prod.json`.
- **Keamanan**: Private EC2 tanpa port 22 publik (akses via AWS SSM Session Manager), IMDSv2 wajib, EBS `gp3` terenkripsi, `DeletionPolicy: Retain`, dan GitHub OIDC *keyless*.

---

## 6. Sample Ansible (`samples/ansible/`)

Setelah VM/EC2 berhasil dibuat oleh **Terraform** (`samples/aws/`, `samples/gcp/`, `samples/azure/`) atau **AWS CloudFormation** (`samples/aws-cloudformation/`), gunakan **Ansible** di [samples/ansible/](ansible/) untuk mengonfigurasi isi OS, hardening, middleware, dan patching secara **agentless** & **idempotent**. Baca panduan detail di [samples/ansible/README.md](ansible/README.md).

### Ringkasan Komponen Sample Ansible

| Komponen | Lokasi | Fungsi Utama |
| :--- | :--- | :--- |
| **Konfigurasi Global** | `ansible/ansible.cfg` & `collections/requirements.yml` | Optimasi SSH (`pipelining`, `ControlPersist`), `forks`, serta deklarasi Galaxy collections (`community.general`, `ansible.posix`, `amazon.aws`). |
| **Inventory & Vault** | `ansible/inventory/dev/` & `ansible/inventory/prod/` | Pemisahan host & `group_vars` per environment, contoh secret `vault.yml.example` untuk **Ansible Vault**, serta **Dynamic Inventory** `aws_ec2.yml` berbasis tag AWS. |
| **Role OS Hardening** | `ansible/roles/os_hardening/` | Hardening SSH (validasi `sshd -t`), parameter kernel `sysctl`, firewall UFW default-deny, Fail2ban jail, dan `unattended-upgrades`. |
| **Role Nginx Reverse Proxy** | `ansible/roles/nginx_app/` | Reverse proxy ke aplikasi backend (`127.0.0.1:8080`), `server_tokens off`, security headers, rate limiting, validasi `nginx -t`, dan endpoint `/healthz`. |
| **Playbooks Modular** | `ansible/playbooks/` | `site.yml` (master orchestrator + rolling update `serial: 1`), `hardening.yml` (khusus baseline security), dan `patching.yml` (OS patching + controlled rolling reboot). |

### Quick Start Menjalankan Sample Ansible

```bash
cd samples/ansible

# 1. Install Galaxy collections
ansible-galaxy collection install -r collections/requirements.yml

# 2. Siapkan file secret terenkripsi (jangan commit plaintext!)
cp inventory/dev/group_vars/vault.yml.example inventory/dev/group_vars/vault.yml
ansible-vault encrypt inventory/dev/group_vars/vault.yml

# 3. Validasi sintaks & dry-run (setara `terraform plan`)
ansible-playbook playbooks/site.yml --syntax-check
ansible-playbook -i inventory/dev/hosts.yml playbooks/site.yml --check --diff --ask-vault-pass

# 4. Eksekusi ke environment dev (atau gunakan inventory/prod/aws_ec2.yml untuk prod)
ansible-playbook -i inventory/dev/hosts.yml playbooks/site.yml --ask-vault-pass
```
