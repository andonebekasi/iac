# Panduan Lengkap Terraform: Penggunaan, CLI, State, Kolaborasi Remote State, Cheatsheet & Troubleshooting

Panduan komprehensif penggunaan **Terraform** (Infrastructure as Code / IaC), mulai dari konsep dasar, detail perintah CLI, cara kerja **State**, kolaborasi tim menggunakan **Remote State di Cloud Storage** (AWS S3, GCS, Azure Blob, OCI, Tencent COS, Alibaba OSS, Huawei OBS, HCP Terraform), contoh implementasi di **AWS, GCP, Azure, OCI, Tencent Cloud, Alibaba Cloud, Huawei Cloud, Proxmox VE, VMware vSphere, & Provider Lainnya**, use case CI/CD (**GitLab CI, GitHub Actions, Jenkins**) beserta **alternatif penyimpanan state**, **Cheatsheet cepat**, hingga **Troubleshooting** masalah yang paling sering terjadi di produksi.

---

## Daftar Isi

1. [Pengenalan & Cara Kerja Terraform](#1-pengenalan--cara-kerja-terraform)
2. [Panduan Penggunaan Terraform (HCL & Konsep Inti)](#2-panduan-penggunaan-terraform-hcl--konsep-inti)
3. [Detail Command Line (`terraform` CLI)](#3-detail-command-line-terraform-cli)
4. [Penjelasan Mendalam: Terraform State](#4-penjelasan-mendalam-terraform-state)
5. [Penggunaan Bersama (Tim) dengan Remote State & Cloud Storage](#5-penggunaan-bersama-tim-dengan-remote-state--cloud-storage)
6. [Cheatsheet Cepat Terraform](#6-cheatsheet-cepat-terraform)
7. [Troubleshooting Masalah Umum](#7-troubleshooting-masalah-umum)
8. [Contoh Penggunaan Terraform di Cloud, Virtualisasi, & Provider Lainnya](#8-contoh-penggunaan-terraform-di-cloud-virtualisasi--provider-lainnya)
9. [Use Case CI/CD (GitLab, GitHub, Jenkins) & Alternatif State Backend](#9-use-case-cicd-gitlab-github-jenkins--alternatif-state-backend)
10. [Penjelasan Mendalam: Terraform Module (Fungsi, Use Case, Contoh & Best Practices)](#10-penjelasan-mendalam-terraform-module-fungsi-use-case-contoh--best-practices)

---

## 1. Pengenalan & Cara Kerja Terraform

**Terraform** adalah tool **Infrastructure as Code (IaC)** bersifat **deklaratif** yang memungkinkan kita mendefinisikan, mem-provision, mengubah, dan menghapus infrastruktur (Cloud seperti AWS, GCP, Azure, Kubernetes, DNS, SaaS, dll.) menggunakan file konfigurasi berformat **HCL (HashiCorp Configuration Language)**.

- **Deklaratif**: Kita menuliskan *desired state* (kondisi akhir yang diinginkan), bukan langkah-langkah prosedural. Terraform otomatis menghitung perubahan (diff) antara konfigurasi, state saat ini, dan infrastruktur nyata.
- **Idempotent**: Menjalankan `terraform apply` berulang kali pada konfigurasi yang sama tidak akan membuat resource duplikat.

### Arsitektur & Alur Kerja

```text
+-------------------+       +-------------------+       +-------------------+
|  Konfigurasi HCL  | ----> |  Terraform Core   | <---> |  Terraform State  |
|  (*.tf, *.tfvars) |       |  (Graph & Plan)   |       | (Local / Remote)  |
+-------------------+       +-------------------+       +-------------------+
                                      |
                                      v (Plugin RPC)
                            +-------------------+
                            |    Providers      |
                            | (AWS, GCP, Azure) |
                            +-------------------+
                                      |
                                      v (REST / gRPC API)
                            +-------------------+
                            |  Infrastruktur    |
                            |  Nyata di Cloud   |
                            +-------------------+
```

### Core Workflow (5 Tahap Utama)

1. **Write**: Tulis definisi infrastruktur di file `.tf`.
2. **Init (`terraform init`)**: Unduh provider plugin, inisialisasi module, dan hubungkan backend state.
3. **Plan (`terraform plan`)**: Bandingkan konfigurasi HCL vs State vs Cloud nyata, lalu tampilkan rencana eksekusi (`+ create`, `~ update`, `- destroy`, `-/+ replace`) tanpa mengubah apa pun.
4. **Apply (`terraform apply`)**: Eksekusi perubahan ke cloud API dan perbarui file State.
5. **Destroy (`terraform destroy`)**: Hapus seluruh resource yang tercatat di state saat tidak lagi dibutuhkan.

### Struktur Direktori & File Standar

```text
project-infra/
├── versions.tf          # Versi Terraform & required_providers
├── backend.tf           # Konfigurasi remote state backend (S3/GCS/Azure)
├── providers.tf         # Konfigurasi provider (region, project, alias)
├── main.tf              # Definisi resource utama & pemanggilan module
├── variables.tf         # Deklarasi input variables
├── locals.tf            # Variabel lokal / ekspresi turunan
├── outputs.tf           # Output yang diekspos setelah apply
├── terraform.tfvars     # Nilai variabel (HATI-HATI jika ada secret!)
├── .terraform.lock.hcl  # Dependency lock file provider (WAJIB di-commit ke Git)
└── modules/             # Module reusable internal
    └── vpc/
        ├── main.tf
        ├── variables.tf
        └── outputs.tf
```

> **Catatan**: Terraform membaca **semua file `*.tf`** di direktori kerja secara bersamaan seolah-olah menjadi satu file besar. Pemisahan file hanya untuk kerapian dan kemudahan pemeliharaan.

---

## 2. Panduan Penggunaan Terraform (HCL & Konsep Inti)

### 2.1. Versi Terraform & Providers (`versions.tf` & `providers.tf`)

```hcl
# versions.tf
terraform {
  required_version = ">= 1.10.0, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.80" # Izinkan 5.80.x s/d 5.99.x, blokir 6.0.0
    }
  }
}

# providers.tf
provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      ManagedBy   = "Terraform"
      Environment = var.environment
    }
  }
}

# Multi-region / Multi-account dengan alias
provider "aws" {
  alias  = "us_east"
  region = "us-east-1"
}
```

**Operator Version Constraint:**
- `= 5.80.0` : Tepat di versi tersebut.
- `>= 5.80.0` : Minimal versi tersebut.
- `~> 5.80` : Pessimistic constraint (mengizinkan versi minor/patch di segmen paling kanan: `>= 5.80, < 6.0`).
- `~> 5.80.0` : Mengizinkan patch saja (`>= 5.80.0, < 5.81.0`).

### 2.2. Resources & Data Sources

- **`resource`**: Membuat, mengelola, dan menghapus infrastruktur.
- **`data`**: Membaca informasi infrastruktur yang *sudah ada* (read-only), tidak ikut dibuat atau dihapus oleh Terraform.

```hcl
# Membaca AMI Ubuntu terbaru secara dinamis (read-only)
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

# Membuat EC2 Instance (dikelola oleh Terraform)
resource "aws_instance" "web" {
  ami           = data.aws_ami.ubuntu.id
  instance_type = var.instance_type

  tags = {
    Name = "${local.name_prefix}-web"
  }
}
```

### 2.3. Variables, Locals, dan Outputs

```hcl
# variables.tf
variable "environment" {
  description = "Nama environment (dev, staging, prod)"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment harus salah satu dari: dev, staging, prod."
  }
}

variable "db_password" {
  description = "Password database"
  type        = string
  sensitive   = true # Menyembunyikan nilai di output CLI (tapi tetap ada di state!)
}

# locals.tf
locals {
  name_prefix = "myapp-${var.environment}"
  common_tags = {
    Project     = "myapp"
    Environment = var.environment
  }
}

# outputs.tf
output "instance_public_ip" {
  description = "Public IP dari web server"
  value       = aws_instance.web.public_ip
}
```

#### Urutan Prioritas Nilai Variabel (dari paling rendah ke paling tinggi)

1. `default` di dalam blok `variable`
2. Environment variables (`TF_VAR_<nama_variabel>`)
3. File `terraform.tfvars` (jika ada)
4. File `terraform.tfvars.json` (jika ada)
5. File `*.auto.tfvars` atau `*.auto.tfvars.json` (urutan alfabetis)
6. Flag CLI `-var="key=val"` dan `-var-file="custom.tfvars"` (**prioritas tertinggi**, urutan terakhir menang)

### 2.4. Meta-Arguments Penting

| Meta-Argument | Fungsi & Contoh |
| :--- | :--- |
| `depends_on` | Menentukan ketergantungan eksplisit jika tidak ada referensi atribut langsung (`depends_on = [aws_iam_role_policy.app]`). |
| `count` | Membuat N salinan resource berdasarkan angka (`count = var.enable_nat ? 1 : 0`). Hindari untuk list dinamis karena indeks bergeser jika elemen tengah dihapus! |
| `for_each` | Membuat resource berdasarkan `map` atau `set` (`for_each = toset(["app", "db"])`). **Lebih disarankan dibanding `count`** untuk koleksi item karena berbasis key stabil. |
| `provider` | Memilih provider alias tertentu (`provider = aws.us_east`). |
| `lifecycle` | Mengatur perilaku perubahan resource (lihat contoh di bawah). |

```hcl
resource "aws_instance" "app" {
  for_each      = toset(["api", "worker"])
  ami           = data.aws_ami.ubuntu.id
  instance_type = "t3.micro"

  tags = { Name = "app-${each.key}" }

  lifecycle {
    create_before_destroy = true  # Buat baru dulu sebelum hapus lama (minim downtime)
    prevent_destroy       = true  # Tolak plan/apply jika resource ini akan terhapus
    ignore_changes        = [ami, tags["LastModified"]] # Abaikan drift pada atribut ini
    # replace_triggered_by = [aws_security_group.web.id]
  }
}
```

### 2.5. Modules

Module adalah folder berisi file `.tf` yang dapat digunakan ulang (reusable) seperti fungsi dalam pemrograman.

```hcl
# Memanggil module lokal
module "vpc" {
  source = "./modules/vpc"

  vpc_cidr    = "10.0.0.0/16"
  environment = var.environment
}

# Memanggil module dari Terraform Registry (selalu pin versi!)
module "s3_bucket" {
  source  = "terraform-aws-modules/s3-bucket/aws"
  version = "4.3.0"

  bucket = "my-company-artifacts-prod"
}

# Memanggil output dari module
output "vpc_id" {
  value = module.vpc.vpc_id
}
```

> Untuk penjelasan lengkap mengenai kegunaan, use case dunia nyata, contoh membuat custom module, `for_each` pada module, hingga best practices, lihat **[Bagian 10: Penjelasan Mendalam Terraform Module](#10-penjelasan-mendalam-terraform-module-fungsi-use-case-contoh--best-practices)**.

### 2.6. Blok Refactoring Modern (Terraform 1.1+ / 1.5+ / 1.7+)

Alih-alih memanipulasi state secara manual lewat CLI, gunakan blok deklaratif berikut agar perubahan tercatat di Git & bisa di-review di Pull Request:

```hcl
# 1. Memindahkan nama resource/module tanpa destroy-recreate (TF >= 1.1)
moved {
  from = aws_instance.web
  to   = module.compute.aws_instance.web["primary"]
}

# 2. Mengimpor resource existing secara deklaratif (TF >= 1.5)
import {
  to = aws_s3_bucket.legacy
  id = "my-existing-bucket-name"
}

# 3. Menghapus resource dari state TANPA menghapusnya di cloud (TF >= 1.7)
removed {
  from = aws_s3_bucket.shared_archive
  lifecycle {
    destroy = false
  }
}
```

---

## 3. Detail Command Line (`terraform` CLI)

### 3.1. Inisialisasi & Validasi

#### `terraform init`
Menyiapkan direktori kerja: mengunduh provider, mengunduh module, dan menginisialisasi backend state.

```bash
terraform init                              # Init standar
terraform init -upgrade                     # Upgrade provider & module sesuai constraint versi
terraform init -reconfigure                 # Ganti konfigurasi backend TANPA migrasi state lama
terraform init -migrate-state               # Ganti backend DAN migrasikan state lama ke backend baru
terraform init -backend-config=env/prod.hcl # Suntikkan konfigurasi backend dinamis (partial config)
terraform init -backend=false               # Init tanpa koneksi backend (berguna di CI untuk validate)
```

#### `terraform fmt` & `terraform validate`
Merapikan format kode HCL dan mengecek validitas sintaks/referensi internal.

```bash
terraform fmt -recursive            # Format seluruh file .tf termasuk subfolder
terraform fmt -check -recursive     # Cek format tanpa mengubah file (exit code != 0 jika tidak rapi; bagus untuk CI)
terraform validate                  # Validasi sintaks & tipe variabel/referensi (butuh init sebelumnya)
```

### 3.2. Plan, Apply, & Destroy

#### `terraform plan`
Menampilkan rencana perubahan secara *dry-run*.

```bash
terraform plan                                # Plan standar
terraform plan -out=tfplan                    # Simpan rencana eksekusi ke binary file (BEST PRACTICE di CI/CD)
terraform plan -var="instance_type=t3.small"  # Override satu variabel
terraform plan -var-file="env/prod.tfvars"    # Gunakan file variabel spesifik
terraform plan -target=module.vpc             # Fokus hanya pada resource/module tertentu (HANYA untuk darurat)
terraform plan -refresh-only                  # Cek drift tanpa mengubah infrastruktur nyata
terraform plan -refresh=false                 # Lewati pengecekan ke cloud API (lebih cepat, berisiko tidak deteksi drift)
terraform plan -destroy                       # Simulasikan rencana destroy
terraform plan -detailed-exitcode             # Exit 0: no change, 1: error, 2: ada perubahan (berguna untuk script/CI)
```

#### `terraform apply`
Menerapkan perubahan ke infrastruktur nyata.

```bash
terraform apply                                # Interaktif (minta konfirmasi "yes")
terraform apply tfplan                         # Eksekusi TEPAT sesuai file plan (tanpa prompt & menjamin konsistensi)
terraform apply -auto-approve                  # Langsung eksekusi tanpa prompt (gunakan hati-hati di automation)
terraform apply -replace="aws_instance.web"    # Paksa recreate satu resource (pengganti `terraform taint` yang deprecated)
terraform apply -refresh-only                  # Sinkronkan file state dengan kondisi nyata di cloud (menerima drift)
terraform apply -parallelism=20                # Ubah jumlah operasi paralel (default: 10)
```

#### `terraform destroy`
Menghapus seluruh resource yang tercatat di state.

```bash
terraform destroy                              # Hapus semua resource (interaktif)
terraform destroy -target=aws_instance.temp    # Hapus hanya satu resource spesifik
```

### 3.3. Inspeksi, Import, & Debugging

```bash
# Output
terraform output                               # Tampilkan semua output
terraform output -raw instance_public_ip       # Nilai mentah tanpa tanda kutip (enak untuk piping bash)
terraform output -json                         # Format JSON (enak diproses dengan jq)

# Inspeksi State & Plan
terraform show                                 # Tampilkan seluruh isi state saat ini (human-readable)
terraform show -json tfplan | jq .             # Inspeksi file plan dalam format JSON
terraform providers                            # Lihat daftar provider yang digunakan proyek & module
terraform providers lock \
  -platform=linux_amd64 \
  -platform=darwin_arm64                       # Perbarui hash .terraform.lock.hcl lintas OS/arsitektur

# Import (CLI klasik; alternatifnya gunakan `import {}` block)
terraform import aws_s3_bucket.example nama-bucket-existing
# Auto-generate konfigurasi HCL dari import block (TF >= 1.5):
terraform plan -generate-config-out=generated.tf

# Interactive Console & Dependency Graph
terraform console                              # Uji ekspresi HCL secara interaktif (mis: merge(), cidrsubnet())
terraform graph | dot -Tsvg > graph.svg        # Visualisasi graf dependensi (butuh Graphviz)

# State Lock Darurat
terraform force-unlock <LOCK_ID>               # Melepas lock yang macet/orphan (PASTIKAN tidak ada proses lain berjalan!)

# Workspaces
terraform workspace list                       # Daftar workspace
terraform workspace new staging                # Buat & pindah ke workspace baru
terraform workspace select prod                # Pindah workspace
terraform workspace show                       # Tampilkan workspace aktif
terraform workspace delete staging             # Hapus workspace (state harus kosong dulu)
```

### 3.4. Environment Variables CLI yang Berguna

| Environment Variable | Fungsi |
| :--- | :--- |
| `TF_VAR_<nama>` | Mengisi input variable `<nama>` tanpa `-var` (contoh: `export TF_VAR_db_password="rahasia"`). |
| `TF_LOG` | Mengaktifkan log detail: `TRACE`, `DEBUG`, `INFO`, `WARN`, `ERROR`. |
| `TF_LOG_CORE` / `TF_LOG_PROVIDER` | Memisahkan level log hanya untuk Terraform Core atau hanya untuk Provider. |
| `TF_LOG_PATH` | Menyimpan output log ke file (contoh: `TF_LOG_PATH=./tf-debug.log`). |
| `TF_IN_AUTOMATION=true` | Menyesuaikan output CLI agar lebih bersih di CI/CD (menghilangkan saran perintah lanjutan). |
| `TF_CLI_ARGS` / `TF_CLI_ARGS_plan` | Menambahkan flag default otomatis ke perintah CLI. |
| `TF_DATA_DIR` | Mengubah lokasi folder `.terraform` (berguna saat berbagi workspace). |

---

## 4. Penjelasan Mendalam: Terraform State

### 4.1. Apa Itu Terraform State?

**Terraform State** (`terraform.tfstate`) adalah file berformat **JSON** yang bertindak sebagai **"source of truth" (catatan memori)** bagi Terraform mengenai seluruh resource nyata yang sedang ia kelola.

### 4.2. Mengapa State Sangat Krusial?

1. **Mapping ke Dunia Nyata**: Kode HCL hanya menulis `resource "aws_instance" "web"`. State-lah yang mencatat bahwa resource tersebut berkorespondensi dengan ID nyata `i-0a1b2c3d4e5f67890` di AWS. Tanpa state, Terraform akan mengira resource belum ada dan mencoba membuat ulang semuanya.
2. **Metadata & Dependency Tracking**: Ketika Anda menghapus sebuah blok resource dari file `.tf`, Terraform tetap tahu resource apa yang harus dihapus dan dalam urutan dependensi yang benar karena informasi tersebut tersimpan di state.
3. **Performance & Caching**: State menyimpan cache atribut seluruh resource. Untuk infrastruktur dengan ribuan resource, `terraform plan -refresh=false` dapat mengandalkan cache state tanpa memanggil ribuan API cloud.
4. **Kolaborasi & State Locking**: Ketika disimpan di remote backend, state memastikan seluruh anggota tim dan pipeline CI/CD melihat kondisi infrastruktur yang sama serta mencegah dua `apply` berjalan bersamaan.

### 4.3. Anatomi File `terraform.tfstate`

```json
{
  "version": 4,
  "terraform_version": "1.10.5",
  "serial": 14,
  "lineage": "a1b2c3d4-1111-2222-3333-444455556666",
  "outputs": {
    "instance_public_ip": {
      "value": "54.123.45.67",
      "type": "string"
    }
  },
  "resources": [
    {
      "mode": "managed",
      "type": "aws_instance",
      "name": "web",
      "provider": "provider[\"registry.terraform.io/hashicorp/aws\"]",
      "instances": [
        {
          "schema_version": 1,
          "attributes": {
            "id": "i-0a1b2c3d4e5f67890",
            "ami": "ami-0abcdef1234567890",
            "instance_type": "t3.micro"
          },
          "dependencies": ["aws_security_group.web"]
        }
      ]
    }
  ]
}
```

- **`serial`**: Nomor urut yang selalu naik setiap kali state dimodifikasi. Mencegah penimpaan oleh state versi lebih lama.
- **`lineage`**: UUID unik yang dibuat saat state pertama kali lahir. Melindungi dari ketidaksengajaan menimpa state proyek A dengan proyek B.

### 4.4. Keamanan State (WAJIB DIPERHATIKAN!)

> **PERINGATAN KRITIS**: File state menyimpan semua atribut resource dalam bentuk **plain-text JSON**, termasuk **password database, private key, token API, dan secret lainnya**, MESKIPUN variabelnya sudah ditandai `sensitive = true`! (`sensitive = true` hanya menyembunyikan tampilan di terminal, **TIDAK** mengenkripsi isi state).

**Aturan Emas Keamanan State:**
1. **JANGAN PERNAH** commit `terraform.tfstate` atau `terraform.tfstate.backup` ke Git!
2. Simpan selalu di **Remote Backend** yang mendukung **Encryption at Rest** (KMS/AES-256) dan **Encryption in Transit** (HTTPS/TLS).
3. Batasi akses baca/tulis bucket state hanya kepada IAM Role/Service Account CI/CD dan engineer yang berwenang (Principle of Least Privilege).
4. Aktifkan **Object Versioning** pada bucket state agar bisa rollback jika state rusak.
5. Gunakan *ephemeral resources* / *write-only attributes* (fitur Terraform 1.10+/1.11+) atau kelola secret melalui Secret Manager (AWS Secrets Manager / GCP Secret Manager / Vault) daripada menyimpannya sebagai resource state biasa.

### 4.5. State Locking & Drift Detection

- **State Locking**: Sebelum menjalankan operasi yang menulis state (`plan`, `apply`, `destroy`, `state mv`), Terraform memperoleh *lock* dari backend. Jika orang lain menjalankan `apply` di saat bersamaan, proses kedua akan gagal dengan pesan lock error—mencegah korupsi state (*race condition*).
- **Drift Detection**: Secara default, setiap `plan`/`apply` akan melakukan *refresh* (menanyakan kondisi terbaru ke Cloud API). Jika seseorang mengubah port Security Group secara manual lewat AWS Console, Terraform akan mendeteksi *drift* tersebut dan menampilkannya di `plan` untuk dikembalikan ke kondisi HCL (atau diadopsi dengan `-refresh-only`).

### 4.6. Perintah Manipulasi State (`terraform state`)

> **Tips Keselamatan**: Selalu backup state sebelum melakukan operasi tulis manual: `terraform state pull > backup-$(date +%Y%m%d-%H%M%S).tfstate`

| Perintah | Fungsi | Contoh |
| :--- | :--- | :--- |
| `terraform state list` | Mendaftar semua alamat resource di state | `terraform state list` atau `terraform state list module.vpc` |
| `terraform state show <addr>` | Melihat detail atribut satu resource di state | `terraform state show 'aws_instance.app["api"]'` |
| `terraform state mv <src> <dst>` | Mengubah alamat resource di state (rename / pindah ke module) tanpa destroy | `terraform state mv aws_instance.web module.web.aws_instance.main` |
| `terraform state rm <addr>` | Melepas resource dari pantauan Terraform (**tidak menghapus di cloud**) | `terraform state rm aws_s3_bucket.manual_managed` |
| `terraform state pull` | Mengunduh remote state terbaru ke stdout | `terraform state pull > state.json` |
| `terraform state push <file>` | Mengunggah state lokal ke remote backend (**SANGAT BERBAHAYA**, hanya untuk disaster recovery) | `terraform state push recovered.tfstate` |
| `terraform state replace-provider` | Mengganti sumber registry provider di state | `terraform state replace-provider registry.terraform.io/-/aws hashicorp/aws` |

> **Best Practice Modern**: Untuk `mv` dan `rm` yang terencana dalam tim, **utamakan blok deklaratif `moved {}` dan `removed {}`** di kode HCL dibanding menjalankan `terraform state mv/rm` langsung dari laptop, agar seluruh perubahan terdokumentasi di Git dan dijalankan oleh CI/CD.

---

## 5. Penggunaan Bersama (Tim) dengan Remote State & Cloud Storage

### 5.1. Mengapa Local State Tidak Bisa Dipakai Bersama Tim?

Jika menggunakan state lokal (`terraform.tfstate` di laptop masing-masing):
1. **State Tidak Sinkron**: Engineer A membuat VPC di laptop A, Engineer B tidak memiliki file state terbaru sehingga Terraform B membuat VPC duplikat atau error.
2. **Tidak Ada Locking**: Engineer A dan B menjalankan `apply` bersamaan → state saling menimpa & korup.
3. **Risiko Keamanan**: Berbagi state lewat Git/Slack/Drive membocorkan kredensial plain-text di dalam file state.

**Solusinya**: Simpan state di **Remote Backend** (Cloud Storage terpusat dengan **Encryption + Versioning + State Locking**).

```text
   Engineer A (Laptop)       Engineer B (Laptop)        CI/CD Pipeline
           \                         |                        /
            \                        |                       /
             +-----------------------+----------------------+
                                     |
                      [ Lock Check & Acquire Lock ]
                                     v
                  +------------------------------------+
                  |   Remote Backend (Cloud Storage)   |
                  |  - AWS S3 (+ Native Lock / DDB)    |
                  |  - Google Cloud Storage (GCS)      |
                  |  - Azure Blob Storage              |
                  |  - HCP Terraform                   |
                  |  * Encrypted + Versioned + IAM *   |
                  +------------------------------------+
```

---

### 5.2. Detail Setup Remote State di Berbagai Cloud Storage

#### A. AWS S3 Backend (Paling Populer)

Mulai **Terraform >= 1.10**, AWS S3 mendukung **Native S3 State Locking** menggunakan conditional write (`use_lockfile = true`), sehingga **tidak wajib lagi membuat tabel DynamoDB**! (Metode lama `dynamodb_table` sudah mulai dideprecate di Terraform 1.11+, namun tetap ditampilkan di bawah untuk referensi versi lama).

**Langkah 1 — Bootstrap Bucket S3** (buat sekali lewat console/CLI atau repo bootstrap terpisah):
- Aktifkan **Versioning** (wajib untuk recovery!).
- Aktifkan **Server-Side Encryption** (`AES256` atau `aws:kms`).
- Aktifkan **Block All Public Access**.
- Batasi bucket policy agar hanya menerima koneksi HTTPS (`aws:SecureTransport = true`) dan IAM role yang diizinkan.

Contoh konfigurasi bootstrap bucket via AWS CLI:
```bash
aws s3api create-bucket \
  --bucket mycompany-terraform-state-prod \
  --region ap-southeast-1 \
  --create-bucket-configuration LocationConstraint=ap-southeast-1

aws s3api put-bucket-versioning \
  --bucket mycompany-terraform-state-prod \
  --versioning-configuration Status=Enabled

aws s3api put-bucket-encryption \
  --bucket mycompany-terraform-state-prod \
  --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'

aws s3api put-public-access-block \
  --bucket mycompany-terraform-state-prod \
  --public-access-block-configuration "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"
```

**Langkah 2 — Konfigurasi `backend.tf`:**
```hcl
# backend.tf (Terraform >= 1.10 — Native S3 Locking, DIREKOMENDASIKAN)
terraform {
  backend "s3" {
    bucket       = "mycompany-terraform-state-prod"
    key          = "network/vpc/terraform.tfstate" # Path unik per komponen/env
    region       = "ap-southeast-1"
    encrypt      = true
    use_lockfile = true # Membuat file .tflock otomatis di S3 untuk state locking
    # kms_key_id = "arn:aws:kms:ap-southeast-1:123456789012:key/..." # Opsional untuk KMS
  }
}
```

<details>
<summary>Catatan untuk Terraform versi &lt; 1.10 (menggunakan DynamoDB Locking)</summary>

Buat tabel DynamoDB dengan Partition Key bernama **`LockID`** (tipe `String`, billing `PAY_PER_REQUEST`), lalu konfigurasi:
```hcl
terraform {
  backend "s3" {
    bucket         = "mycompany-terraform-state-prod"
    key            = "network/vpc/terraform.tfstate"
    region         = "ap-southeast-1"
    encrypt        = true
    dynamodb_table = "terraform-state-locks"
  }
}
```
</details>

**Izin IAM Minimum untuk Pengguna / CI Role:**
- `s3:ListBucket` pada `arn:aws:s3:::mycompany-terraform-state-prod`
- `s3:GetObject`, `s3:PutObject`, `s3:DeleteObject` pada `arn:aws:s3:::mycompany-terraform-state-prod/network/vpc/*` (perhatikan `DeleteObject` dibutuhkan agar native `use_lockfile` dapat menghapus file `.tflock` setelah selesai).

---

#### B. Google Cloud Storage (GCS) Backend

GCS sudah memiliki **Native State Locking** secara otomatis (menggunakan object generation preconditions), sehingga tidak memerlukan layanan tambahan.

**Langkah 1 — Buat Bucket GCS:**
```bash
gcloud storage buckets create gs://mycompany-tf-state-prod \
  --location=asia-southeast2 \
  --uniform-bucket-level-access \
  --public-access-prevention

gcloud storage buckets update gs://mycompany-tf-state-prod --versioning
```

**Langkah 2 — Konfigurasi `backend.tf`:**
```hcl
terraform {
  backend "gcs" {
    bucket = "mycompany-tf-state-prod"
    prefix = "network/vpc" # State tersimpan di gs://mycompany-tf-state-prod/network/vpc/default.tfstate
    # encryption_key = ... # Opsional CMEK (atau set via env GOOGLE_ENCRYPTION_KEY)
  }
}
```
- **Autentikasi**: Gunakan Application Default Credentials (`gcloud auth application-default login` untuk lokal, atau Workload Identity Federation untuk CI/CD).
- **IAM Role**: Berikan `roles/storage.objectAdmin` pada bucket state (atau custom role dengan `storage.objects.get/create/delete/list`).

---

#### C. Azure Blob Storage (`azurerm`) Backend

Azure Blob Storage juga mendukung **Native State Locking** secara otomatis menggunakan mekanisme **Blob Lease**.

**Langkah 1 — Buat Storage Account & Container:**
```bash
az group create --name rg-tfstate --location southeastasia
az storage account create \
  --name stmycompanytfstate \
  --resource-group rg-tfstate \
  --sku Standard_LRS \
  --encryption-services blob \
  --min-tls-version TLS1_2 \
  --allow-blob-public-access false

# Aktifkan versioning & soft delete
az storage account blob-service-properties update \
  --account-name stmycompanytfstate \
  --enable-versioning true \
  --enable-delete-retention true \
  --delete-retention-days 30

az storage container create --name tfstate --account-name stmycompanytfstate
```

**Langkah 2 — Konfigurasi `backend.tf`:**
```hcl
terraform {
  backend "azurerm" {
    resource_group_name  = "rg-tfstate"
    storage_account_name = "stmycompanytfstate"
    container_name       = "tfstate"
    key                  = "prod/network-vpc.tfstate"
    use_azuread_auth     = true # Gunakan Azure AD / Entra ID RBAC, hindari Shared Access Key!
  }
}
```
- **RBAC**: Berikan role **Storage Blob Data Contributor** kepada user/Service Principal/Managed Identity.

---

#### D. Oracle Cloud Infrastructure (OCI) Object Storage Backend

OCI Object Storage mendukung **S3-Compatible API** sehingga dapat digunakan langsung dengan `backend "s3"` (termasuk native state locking via `use_lockfile = true` di Terraform >= 1.10!).

**Langkah 1 — Buat Bucket OCI + Customer Secret Key:**
- Buat bucket (misal `tfstate-prod`) dengan **Object Versioning = Enabled** dan Visibility = **Private**.
- Buat **Customer Secret Key** (Access Key & Secret Key) pada user OCI IAM untuk S3-Compatible API.
- Cek Object Storage **Namespace** Anda (`oci os ns get`).

**Langkah 2 — Konfigurasi `backend.tf`:**
```hcl
terraform {
  backend "s3" {
    bucket = "tfstate-prod"
    key    = "network/vcn/terraform.tfstate"
    region = "ap-singapore-1"

    endpoints = {
      s3 = "https://<OCI_NAMESPACE>.compat.objectstorage.ap-singapore-1.oraclecloud.com"
    }

    use_lockfile                = true # Native locking via .tflock di OCI Object Storage
    skip_region_validation      = true
    skip_credentials_validation = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true
    use_path_style              = true
  }
}
```
Set kredensial Customer Secret Key via environment variables (`AWS_ACCESS_KEY_ID` & `AWS_SECRET_ACCESS_KEY`) atau `~/.aws/credentials`. *(Alternatif lain di OCI: gunakan `backend "http"` dengan Pre-Authenticated Request (PAR), namun tidak mendukung state locking).*

---

#### E. HCP Terraform (Terraform Cloud)

Jika tidak ingin mengelola bucket storage, locking, dan CI runner sendiri, **HCP Terraform** menyediakan managed remote state + remote execution + policy checks (Sentinel/OPA) + RBAC + drift detection otomatis.

```hcl
terraform {
  cloud {
    organization = "mycompany"

    workspaces {
      name = "app-prod"
    }
  }
}
```
Login sekali dengan `terraform login`, lalu `terraform init`.

#### F. Backend S3-Compatible Lainnya (MinIO, Cloudflare R2, DigitalOcean Spaces, Ceph)

Gunakan `backend "s3"` dengan konfigurasi `endpoints`, `skip_credentials_validation = true`, `skip_region_validation = true`, `skip_requesting_account_id = true`, dan `use_path_style = true` (sesuai kebutuhan provider storage). Lihat detail contoh MinIO pada [Bagian 9.4](#94-alternatif-penyimpanan-state-selain-public-cloud-storage).

---

### 5.3. Cara Migrasi dari Local State ke Remote Backend

1. **Backup dulu state lokal Anda**:
   ```bash
   cp terraform.tfstate terraform.tfstate.manual-backup
   ```
2. Tambahkan blok `backend "..." {}` di `backend.tf`.
3. Jalankan migrasi:
   ```bash
   terraform init -migrate-state
   ```
   Terraform akan bertanya: *"Do you want to copy existing state to the new backend?"* → ketik **`yes`**.
4. **Verifikasi**:
   ```bash
   terraform state list
   terraform plan   # Harus menunjukkan: "No changes. Your infrastructure matches the configuration."
   ```
5. Cek di Cloud Storage bahwa file state sudah terunggah, lalu hapus `terraform.tfstate` dan `terraform.tfstate.manual-backup` dari laptop Anda agar tidak tersisa secret lokal.

---

### 5.4. Partial Backend Configuration (Multi-Environment DRY)

Di Terraform, blok `backend {}` **TIDAK BOLEH** berisi variabel (`var.*` tidak diizinkan karena backend diinisialisasi sebelum variabel dievaluasi). Solusinya adalah **Partial Configuration**:

```hcl
# backend.tf (hanya deklarasikan tipe & parameter umum)
terraform {
  backend "s3" {
    encrypt      = true
    use_lockfile = true
  }
}
```

Buat file konfigurasi per environment:
```hcl
# env/prod.s3.tfbackend
bucket = "mycompany-terraform-state-prod"
key    = "app/prod/terraform.tfstate"
region = "ap-southeast-1"
```

Jalankan init dengan flag `-backend-config`:
```bash
terraform init -reconfigure -backend-config=env/prod.s3.tfbackend
terraform plan -var-file=env/prod.tfvars
```

---

### 5.5. Berbagi Data Antar Tim / Antar State (`terraform_remote_state`)

Misalnya **Tim Network** mengelola VPC di state `network/vpc/terraform.tfstate`, dan **Tim Aplikasi** butuh `vpc_id` dan `private_subnet_ids` untuk men-deploy Kubernetes/EC2.

**Di repo Tim Network (`outputs.tf`):**
```hcl
output "vpc_id" {
  value = aws_vpc.main.id
}
output "private_subnet_ids" {
  value = aws_subnet.private[*].id
}
```

**Di repo Tim Aplikasi (`data.tf`):**
```hcl
data "terraform_remote_state" "network" {
  backend = "s3"

  config = {
    bucket = "mycompany-terraform-state-prod"
    key    = "network/vpc/terraform.tfstate"
    region = "ap-southeast-1"
  }
}

resource "aws_instance" "app" {
  subnet_id = data.terraform_remote_state.network.outputs.private_subnet_ids[0]
  # ...
}
```

> **Catatan Keamanan & Arsitektur**: Membaca `terraform_remote_state` mengharuskan Tim Aplikasi memiliki izin `s3:GetObject` ke **seluruh file state** Tim Network (termasuk atribut sensitif lain di state tersebut). Untuk arsitektur produksi yang lebih aman (*loosely coupled*), alternatif terbaik adalah Tim Network menyimpan output non-sensitif (seperti `vpc_id`) ke **AWS SSM Parameter Store / GCP Secret Manager / Consul**, lalu Tim Aplikasi membacanya via `data "aws_ssm_parameter"`.

---

### 5.6. Strategi Isolasi State & Kolaborasi Tim

#### 1. Directory-Based Isolation vs Terraform Workspaces

| Aspek | Pemisahan Folder (`envs/dev`, `envs/prod`) | Terraform Workspaces (`default`, `dev`, `prod`) |
| :--- | :--- | :--- |
| **Isolasi Backend / Akun Cloud** | Sangat kuat (bisa beda bucket & beda AWS Account/GCP Project per env) | Lemah (semua workspace berbagi 1 bucket & backend yang sama) |
| **Visibilitas di Git** | Sangat jelas — terlihat langsung dari struktur direktori | Tersembunyi — harus cek `terraform workspace show` agar tidak salah `apply` ke `prod`! |
| **Perbedaan Konfigurasi Antar Env** | Mudah dikustomisasi (mis: `prod` punya HA/WAF, `dev` tidak) | Rumit (banyak kondisi `terraform.workspace == "prod" ? ... : ...`) |
| **Rekomendasi** | **DIREKOMENDASIKAN** untuk memisahkan `dev`, `staging`, `prod` | Cocok untuk ephemeral/preview environment (mis: per-PR) yang identik |

#### 2. Pisahkan State Berdasarkan Blast Radius (Layering)

Jangan masukkan seluruh infrastruktur perusahaan ke dalam **1 file state raksasa** (lambat saat `plan`, lock menghambat semua tim, dan satu kesalahan bisa berdampak luas). Pecah berdasarkan siklus hidup & kepemilikan:

```text
infra/
├── modules/                 # Reusable modules (vpc, rds, eks, s3)
└── live/
    ├── dev/
    │   ├── 01-network/      # state: dev/network.tfstate    (jarang berubah)
    │   ├── 02-database/     # state: dev/database.tfstate   (kritis, stateful)
    │   └── 03-compute/      # state: dev/compute.tfstate    (sering berubah)
    └── prod/
        ├── 01-network/      # state: prod/network.tfstate
        ├── 02-database/     # state: prod/database.tfstate
        └── 03-compute/      # state: prod/compute.tfstate
```

#### 3. Alur Kerja Tim (GitOps / CI-CD Workflow)

Hindari menjalankan `terraform apply` ke **production** langsung dari laptop developer. Gunakan alur berbasis Pull Request (GitHub Actions, GitLab CI, Atlantis, Spacelift, atau HCP Terraform):

1. Developer membuat branch baru (`feat/add-redis`), mengedit kode `.tf`, lalu menjalankan `terraform fmt` & `terraform validate`.
2. Developer membuka **Pull Request (PR)**.
3. **CI Pipeline otomatis berjalan** pada PR:
   - `terraform fmt -check -recursive`
   - `terraform init`
   - `terraform validate`
   - Security & lint scan (mis: `tflint`, `checkov` / `trivy`)
   - `terraform plan -out=tfplan` → hasilnya diposting otomatis sebagai komentar di PR.
4. Peer/Tech Lead me-review kode dan output `plan` (pastikan tidak ada `destroy` yang tidak disengaja!).
5. PR di-merge ke branch `main`.
6. **CD Pipeline berjalan** (dengan approval gate untuk `prod`): mengeksekusi `terraform apply` menggunakan Service Account / IAM Role khusus CI (dengan OIDC tanpa static keys).

---

## 6. Cheatsheet Cepat Terraform

### 6.1. CLI Cheatsheet

```bash
# --- Siklus Dasar ---
terraform init                              # Inisialisasi working directory
terraform init -upgrade                     # Upgrade provider & module
terraform init -reconfigure                 # Ganti backend tanpa migrasi
terraform init -migrate-state               # Ganti backend + migrasi state
terraform fmt -recursive                    # Rapikan format kode HCL
terraform validate                          # Cek validitas konfigurasi
terraform plan -out=tfplan                  # Buat & simpan rencana perubahan
terraform apply tfplan                      # Terapkan rencana perubahan
terraform destroy                           # Hapus semua resource di state

# --- Target, Replace & Drift ---
terraform plan -target=module.vpc           # Plan satu target saja (darurat)
terraform apply -replace="aws_instance.web" # Paksa recreate 1 resource
terraform plan -refresh-only                # Cek drift cloud vs state
terraform apply -refresh-only               # Update state agar sesuai cloud

# --- State Management ---
terraform state list                        # Daftar semua resource di state
terraform state show <resource_addr>        # Lihat detail atribut di state
terraform state mv <src> <dst>              # Pindah/rename alamat di state
terraform state rm <resource_addr>          # Hapus dari state (aman di cloud)
terraform state pull > backup.tfstate       # Unduh remote state
terraform force-unlock <LOCK_ID>            # Lepas state lock yang nyangkut

# --- Output, Import & Lainnya ---
terraform output                            # Lihat semua output
terraform output -raw <nama_output>         # Ambil output mentah
terraform import <addr> <cloud_id>          # Import resource existing
terraform console                           # REPL uji fungsi & ekspresi HCL
terraform providers lock -platform=linux_amd64 -platform=darwin_arm64
```

### 6.2. HCL Expressions & Functions Cheatsheet

```hcl
# Ternary conditional
instance_type = var.env == "prod" ? "m6i.large" : "t3.micro"

# Splat expression (mengambil atribut dari list resource/object)
subnet_ids = aws_subnet.private[*].id

# For expression (transformasi list & map)
upper_names = [for s in var.names : upper(s) if s != ""]
user_map    = { for u in var.users : u.id => u.email }

# Dynamic block (menghasilkan nested block berulang)
dynamic "ingress" {
  for_each = var.allowed_ports
  content {
    from_port   = ingress.value
    to_port     = ingress.value
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Fungsi built-in yang paling sering dipakai
merge(local.common_tags, { Name = "web" })        # Gabungkan map
concat(var.list_a, var.list_b)                    # Gabungkan list
coalesce(var.custom_name, "default-name")         # Ambil nilai non-null/non-empty pertama
try(var.config.timeout, 30)                       # Fallback aman jika key tidak ada
lookup(var.ami_map, var.region, "ami-default")    # Cari key di map dengan default
cidrsubnet("10.0.0.0/16", 8, 1)                   # Hasil: "10.0.1.0/24"
file("${path.module}/scripts/init.sh")            # Baca file teks
templatefile("${path.module}/tpl.tftpl", { x = 1 }) # Render template
jsonencode({ Version = "2012-10-17", Statement = [] })
```

### 6.3. `.gitignore` Standar untuk Proyek Terraform

```gitignore
# Folder plugin & cache lokal
**/.terraform/*

# File state & backup (WAJIB DIABAIKAN! Mengandung secret)
*.tfstate
*.tfstate.*

# File binary plan (bisa mengandung secret!)
*.tfplan
tfplan

# Log crash & debug
crash.log
crash.*.log
*.log

# File variabel rahasia (opsional: commit *.tfvars.example sebagai template)
*.tfvars
*.tfvars.json
!*.example.tfvars

# Override files
override.tf
override.tf.json
*_override.tf
*_override.tf.json

# CLI config
.terraformrc
terraform.rc
```

> **Ingat**: **JANGAN** masukkan `.terraform.lock.hcl` ke `.gitignore`! File `.terraform.lock.hcl` **harus di-commit ke Git** agar seluruh tim dan CI menggunakan versi serta checksum provider yang persis sama.

---

## 7. Troubleshooting Masalah Umum

### 7.1. `Error acquiring the state lock` (State Lock Nyangkut)

**Gejala:**
```text
Error: Error acquiring the state lock
Lock Info:
  ID:        9f8e7d6c-1234-5678-90ab-cdef12345678
  Path:      mycompany-terraform-state-prod/app/terraform.tfstate
  Operation: OperationTypeApply
  Who:       andi@workstation
  Created:   2026-12-02 06:15:22 UTC
```

**Penyebab:**
1. Ada rekan tim atau pipeline CI/CD yang *sedang benar-benar menjalankan* `plan`/`apply`.
2. Proses sebelumnya mati mendadak (`Ctrl+C` paksa, laptop mati, CI runner OOM/timeout) sebelum sempat melepas lock.

**Solusi:**
1. **CEK DULU** kolom `Who` dan `Created`. Konfirmasi ke orang tersebut / cek log CI bahwa tidak ada proses Terraform yang masih berjalan!
2. Jika sudah dipastikan prosesnya mati (orphan lock), lepaskan lock menggunakan Lock ID yang tertera:
   ```bash
   terraform force-unlock 9f8e7d6c-1234-5678-90ab-cdef12345678
   ```
3. Jalankan `terraform plan` untuk memastikan kondisi infrastruktur dan state sinkron (karena proses yang terpotong mungkin menyisakan resource setengah jadi).

---

### 7.2. `Resource already exists` / `EntityAlreadyExists`

**Gejala:** `terraform apply` gagal karena bucket S3 / IAM Role / DNS Record dengan nama tersebut sudah ada di cloud, tetapi belum tercatat di state Terraform.

**Penyebab:** Resource dibuat manual di Console, dibuat proyek lain, atau sempat gagal di tengah `apply` sebelumnya.

**Solusi (Cara Modern — `import {}` block):**
1. Tambahkan blok `import` di kode HCL:
   ```hcl
   import {
     to = aws_s3_bucket.logs
     id = "mycompany-app-logs-prod"
   }
   ```
2. Jalankan `terraform plan` untuk memeriksa apakah konfigurasi HCL sudah cocok dengan kondisi resource di cloud (perbaiki diff yang muncul jika tidak ingin mengubah resource existing).
3. Jalankan `terraform apply`. Setelah sukses, blok `import {}` boleh dihapus.

*(Cara CLI klasik: `terraform import aws_s3_bucket.logs mycompany-app-logs-prod`)*

---

### 7.3. Configuration Drift (Perubahan Manual di Cloud Console)

**Gejala:** `terraform plan` menampilkan perubahan tak terduga (misal: port firewall atau instance size berubah) padahal kode `.tf` tidak diubah.

**Solusi:**
1. Jalankan `terraform plan -refresh-only` untuk melihat daftar persis apa yang berubah di cloud.
2. Putuskan bersama tim:
   - **Kembalikan ke standar kode HCL (remediate)**: Jalankan `terraform apply` biasa agar perubahan manual ditimpa kembali sesuai Git.
   - **Adopsi perubahan manual**: Perbarui kode `.tf` agar cocok dengan perubahan di cloud, lalu jalankan `terraform plan` sampai hasilnya *No changes*.
   - **Abaikan atribut tertentu** (mis: atribut yang memang diubah oleh autoscaler eksternal): Tambahkan `lifecycle { ignore_changes = [desired_capacity] }`.

---

### 7.4. `Provider checksum / lock file mismatch` (`.terraform.lock.hcl`)

**Gejala:**
```text
Error: Inconsistent dependency lock file
The following dependency selections recorded in the lock file are inconsistent with the current configuration...
```
Atau error `the cached package does not match any of the checksums recorded in the dependency lock file`.

**Penyebab:** Developer menggunakan macOS (`darwin_arm64`) lalu meng-commit `.terraform.lock.hcl` yang hanya berisi hash macOS, sehingga gagal ketika dijalankan di CI Linux (`linux_amd64`).

**Solusi:**
Generate hash lintas platform sekaligus dan commit ulang `.terraform.lock.hcl`:
```bash
terraform providers lock \
  -platform=linux_amd64 \
  -platform=linux_arm64 \
  -platform=darwin_arm64 \
  -platform=darwin_amd64
```
Jika versi provider di `versions.tf` baru saja diubah, jalankan `terraform init -upgrade`.

---

### 7.5. `Error: Cycle` (Circular Dependency)

**Gejala:** `Error: Cycle: aws_security_group.a, aws_security_group.b`

**Penyebab:** Resource A mereferensikan atribut Resource B, dan Resource B juga mereferensikan atribut Resource A (contoh klasik: 2 Security Group saling mengizinkan traffic secara inline).

**Solusi:** Pecah aturan menjadi resource terpisah!
```hcl
# JANGAN buat ingress inline saling menunjuk; pisahkan jadi resource rule terpisah:
resource "aws_vpc_security_group_ingress_rule" "a_from_b" {
  security_group_id            = aws_security_group.a.id
  referenced_security_group_id = aws_security_group.b.id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
}
```

---

### 7.6. Menghapus Elemen `count` Menyebabkan Resource Lain Ter-Destroy & Recreate

**Gejala:** Punya `users = ["alice", "bob", "charlie"]` memakai `count`. Saat `"alice"` (index 0) dihapus, Terraform ingin menghancurkan & membuat ulang `"bob"` dan `"charlie"` karena indeks mereka bergeser!

**Solusi:** Migrasi dari `count` ke `for_each` menggunakan blok `moved {}` agar **zero downtime / zero recreate**:
```hcl
resource "aws_iam_user" "team" {
  for_each = toset(["bob", "charlie"])
  name     = each.key
}

moved {
  from = aws_iam_user.team[1]
  to   = aws_iam_user.team["bob"]
}
moved {
  from = aws_iam_user.team[2]
  to   = aws_iam_user.team["charlie"]
}
```

---

### 7.7. `Invalid for_each / count argument` (Value Cannot Be Determined Until Apply)

**Gejala:**
```text
The "for_each" map includes keys derived from resource attributes that cannot be determined until apply
```

**Penyebab:** Key di `for_each` (atau angka di `count`) bergantung pada atribut yang baru muncul setelah cloud membuat resource (misalnya `aws_subnet.x.id` atau hasil modul lain yang belum dibuat).

**Solusi:**
1. **Terbaik (Desain)**: Gunakan key statis yang sudah diketahui sebelum `apply` (misalnya key map `"subnet-a"`, `"subnet-b"`), sementara ID dinamisnya ditaruh di dalam *value* map, bukan di *key*.
2. **Sementara (Bootstrap 2 tahap)**: Apply dulu resource induk dengan `-target`, lalu jalankan `apply` penuh:
   ```bash
   terraform apply -target=module.vpc
   terraform apply
   ```

---

### 7.8. `Backend configuration changed`

**Gejala:**
```text
Error: Backend configuration changed
A change in the backend configuration has been detected, which may require migrating existing state.
```

**Solusi:** Pilih sesuai maksud Anda:
- Ingin **pindah backend & bawa data state lama** ke backend baru:
  ```bash
  terraform init -migrate-state
  ```
- Ingin **ganti backend secara bersih** (state baru sudah ada di backend tujuan, atau ingin mulai ulang tanpa memindahkan state lokal):
  ```bash
  terraform init -reconfigure
  ```

---

### 7.9. State Rusak (Corrupted) atau Terhapus Tidak Sengaja — Cara Rollback

Jika Object Versioning aktif di S3 / GCS / Azure Blob:
1. Buka Console Cloud Storage (atau pakai CLI) pada bucket state, lihat **Versions** dari file `terraform.tfstate`.
2. Unduh versi terakhir yang sehat (sebelum insiden), misal simpan sebagai `recovered.tfstate`.
3. Periksa isi file JSON dan pastikan angka `serial` pada file yang akan di-push **lebih besar** (atau restore langsung versi tersebut di Cloud Storage sebagai *current version*).
4. Jika menggunakan CLI Terraform:
   ```bash
   # Cek dulu kondisi state saat ini & backup
   terraform state pull > broken-backup.tfstate

   # Jika perlu menimpa state dengan versi pemulihan (pastikan serial >= serial saat ini)
   terraform state push recovered.tfstate
   ```
5. Jalankan `terraform plan` untuk memverifikasi kesesuaian state dengan infrastruktur nyata.

---

### 7.10. Resource Gagal Dihapus (`DependencyViolation` / `prevent_destroy` / Stuck)

- **`Instance cannot be destroyed` (`prevent_destroy = true`)**: Ini pengaman yang sengaja dipasang. Ubah `prevent_destroy = false` di kode `.tf` (via PR & review), baru jalankan destroy.
- **`DependencyViolation` (mis: Subnet / Security Group tidak bisa dihapus)**: Ada resource di luar Terraform (misal ENI dari Lambda, Load Balancer buatan Kubernetes Ingress, atau manual EC2) yang masih menempel. Cek di Cloud Console resource apa yang masih menggunakan subnet/SG tersebut, bersihkan dulu, lalu jalankan ulang `terraform destroy`.
- **Timeout saat membuat/menghapus resource besar (RDS/EKS/CloudFront)**: Tambahkan blok `timeouts` pada resource terkait:
  ```hcl
  resource "aws_db_instance" "main" {
    # ...
    timeouts {
      create = "60m"
      delete = "60m"
    }
  }
  ```

---

### 7.11. Cara Debugging Tingkat Lanjut

Saat pesan error dari provider kurang jelas (misalnya error API cloud, timeout jaringan, atau masalah IAM):

```bash
# Aktifkan debug logging dan simpan ke file (agar terminal tidak penuh)
TF_LOG=DEBUG TF_LOG_PATH=./terraform-debug.log terraform plan

# Atau hanya log dari provider (mengurangi noise Terraform Core)
TF_LOG_PROVIDER=TRACE TF_LOG_PATH=./provider-trace.log terraform apply
```

> **Hati-hati**: File `terraform-debug.log` (terutama level `TRACE`) dapat mencatat header otorisasi, token, dan request body API. **Jangan pernah membagikan atau meng-commit log debug ke repo/ticket publik tanpa sanitasi!**


---

## 8. Contoh Penggunaan Terraform di Cloud, Virtualisasi, & Provider Lainnya

Bagian ini menampilkan contoh nyata yang siap dijalankan di berbagai platform — mulai dari Public Cloud (**AWS, GCP, Azure, OCI, Tencent Cloud, Alibaba Cloud, Huawei Cloud**), Virtualisasi On-Premise (**Proxmox VE, VMware vSphere**), hingga ekosistem lain (**DigitalOcean, Cloudflare, Kubernetes/Helm, Docker**): cara autentikasi, konfigurasi provider + remote backend, serta contoh pembuatan resource.

---

### 8.1. Contoh di AWS (Amazon Web Services)

**Cara Autentikasi:**
- **Lokal (Developer)**: `aws sso login --profile dev` lalu `export AWS_PROFILE=dev` (atau `aws configure`).
- **CI/CD (Produksi)**: Gunakan **OIDC / IAM Role Assumption** (tanpa static access key).

```hcl
# main.tf (AWS: VPC + Subnet + Security Group + EC2 Instance)
terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.80"
    }
  }

  backend "s3" {
    bucket       = "mycompany-tfstate-prod"
    key          = "aws/web-app/terraform.tfstate"
    region       = "ap-southeast-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = "ap-southeast-1"
}

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  tags                 = { Name = "demo-vpc" }
}

resource "aws_internet_gateway" "gw" {
  vpc_id = aws_vpc.main.id
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "ap-southeast-1a"
  map_public_ip_on_launch = true
  tags                    = { Name = "demo-public-subnet" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.gw.id
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "web" {
  name        = "demo-web-sg"
  description = "Allow HTTP & HTTPS"
  vpc_id      = aws_vpc.main.id
}

resource "aws_vpc_security_group_ingress_rule" "http" {
  security_group_id = aws_security_group.web.id
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "all_out" {
  security_group_id = aws_security_group.web.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

resource "aws_instance" "web" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.web.id]

  tags = { Name = "demo-web-ec2" }
}

output "aws_web_public_ip" {
  value = aws_instance.web.public_ip
}
```

---

### 8.2. Contoh di GCP (Google Cloud Platform)

**Cara Autentikasi:**
- **Lokal (Developer)**: `gcloud auth application-default login` (ADC).
- **CI/CD (Produksi)**: Gunakan **Workload Identity Federation (WIF)** (hindari mendownload JSON key Service Account statis).

```hcl
# main.tf (GCP: VPC Network + Subnet + Firewall + Compute Engine VM)
terraform {
  required_version = ">= 1.10.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.10"
    }
  }

  backend "gcs" {
    bucket = "mycompany-gcp-tfstate-prod"
    prefix = "gcp/web-app"
  }
}

provider "google" {
  project = var.gcp_project_id
  region  = "asia-southeast2" # Jakarta
  zone    = "asia-southeast2-a"
}

variable "gcp_project_id" {
  type = string
}

resource "google_compute_network" "vpc" {
  name                    = "demo-vpc"
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "subnet" {
  name          = "demo-subnet-jkt"
  ip_cidr_range = "10.10.1.0/24"
  region        = "asia-southeast2"
  network       = google_compute_network.vpc.id
}

resource "google_compute_firewall" "allow_http" {
  name    = "demo-allow-http"
  network = google_compute_network.vpc.name

  allow {
    protocol = "tcp"
    ports    = ["80", "443"]
  }

  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["web-server"]
}

resource "google_compute_instance" "web" {
  name         = "demo-web-vm"
  machine_type = "e2-micro"
  zone         = "asia-southeast2-a"
  tags         = ["web-server"]

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.subnet.id
    access_config {} # Memberikan Ephemeral Public IP
  }
}

output "gcp_web_public_ip" {
  value = google_compute_instance.web.network_interface[0].access_config[0].nat_ip
}
```

---

### 8.3. Contoh di Azure (Microsoft Azure)

**Cara Autentikasi:**
- **Lokal (Developer)**: `az login` lalu `az account set --subscription "<SUBSCRIPTION_ID>"`.
- **CI/CD (Produksi)**: Gunakan **Federated Credentials (OIDC)** pada App Registration / User-Assigned Managed Identity (`ARM_USE_OIDC=true`).

```hcl
# main.tf (Azure: Resource Group + VNet + Subnet + NSG + Linux VM)
terraform {
  required_version = ">= 1.10.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.10"
    }
  }

  backend "azurerm" {
    resource_group_name  = "rg-tfstate"
    storage_account_name = "stmycompanytfstate"
    container_name       = "tfstate"
    key                  = "azure/web-app.tfstate"
    use_azuread_auth     = true
  }
}

provider "azurerm" {
  features {}
  subscription_id = var.azure_subscription_id
}

variable "azure_subscription_id" {
  type = string
}

variable "ssh_public_key" {
  type = string
}

resource "azurerm_resource_group" "rg" {
  name     = "rg-demo-web"
  location = "southeastasia"
}

resource "azurerm_virtual_network" "vnet" {
  name                = "vnet-demo"
  address_space       = ["10.20.0.0/16"]
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
}

resource "azurerm_subnet" "subnet" {
  name                 = "snet-web"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.20.1.0/24"]
}

resource "azurerm_public_ip" "web" {
  name                = "pip-demo-web"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

resource "azurerm_network_interface" "nic" {
  name                = "nic-demo-web"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.subnet.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.web.id
  }
}

resource "azurerm_linux_virtual_machine" "web" {
  name                = "vm-demo-web"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  size                = "Standard_B1s"
  admin_username      = "azureuser"
  network_interface_ids = [azurerm_network_interface.nic.id]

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

output "azure_web_public_ip" {
  value = azurerm_public_ip.web.ip_address
}
```

---

### 8.4. Contoh di OCI (Oracle Cloud Infrastructure)

**Cara Autentikasi:**
- **Lokal (Developer)**: File konfigurasi `~/.oci/config` (API Signing Key) via `oci setup config`, atau environment variables (`TF_VAR_tenancy_ocid`, `OCI_AUTH=APIKey`).
- **CI/CD / Runner di dalam OCI**: Gunakan **Instance Principal** (`auth = "InstancePrincipal"`) atau **Workload Identity / OIDC** agar tidak perlu menyimpan private key statis.

```hcl
# main.tf (OCI: VCN + Internet Gateway + Subnet + Compute Instance)
terraform {
  required_version = ">= 1.10.0"

  required_providers {
    oci = {
      source  = "oracle/oci"
      version = "~> 6.20"
    }
  }

  # Remote state menggunakan OCI Object Storage (S3-Compatible API + Native Lockfile)
  backend "s3" {
    bucket = "tfstate-prod"
    key    = "oci/web-app/terraform.tfstate"
    region = "ap-singapore-1"

    endpoints = {
      s3 = "https://<OCI_NAMESPACE>.compat.objectstorage.ap-singapore-1.oraclecloud.com"
    }

    use_lockfile                = true
    skip_region_validation      = true
    skip_credentials_validation = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true
    use_path_style              = true
  }
}

provider "oci" {
  # Membaca profil DEFAULT dari ~/.oci/config (atau set auth = "InstancePrincipal" di runner OCI)
  config_file_profile = "DEFAULT"
  region              = "ap-singapore-1"
}

variable "compartment_ocid" {
  type = string
}

variable "ssh_public_key" {
  type = string
}

data "oci_identity_availability_domains" "ads" {
  compartment_id = var.compartment_ocid
}

data "oci_core_images" "ubuntu" {
  compartment_id           = var.compartment_ocid
  operating_system         = "Canonical Ubuntu"
  operating_system_version = "24.04"
  shape                    = "VM.Standard.E4.Flex"
  sort_by                  = "TIMECREATED"
  sort_order               = "DESC"
}

resource "oci_core_vcn" "main" {
  compartment_id = var.compartment_ocid
  cidr_blocks    = ["10.30.0.0/16"]
  display_name   = "demo-oci-vcn"
  dns_label      = "demovcn"
}

resource "oci_core_internet_gateway" "igw" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.main.id
  display_name   = "demo-igw"
}

resource "oci_core_route_table" "public" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.main.id
  display_name   = "demo-public-rt"

  route_rules {
    destination       = "0.0.0.0/0"
    network_entity_id = oci_core_internet_gateway.igw.id
  }
}

resource "oci_core_subnet" "public" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.main.id
  cidr_block     = "10.30.1.0/24"
  display_name   = "demo-public-subnet"
  dns_label      = "public"
  route_table_id = oci_core_route_table.public.id
}

resource "oci_core_instance" "web" {
  availability_domain = data.oci_identity_availability_domains.ads.availability_domains[0].name
  compartment_id      = var.compartment_ocid
  display_name        = "demo-oci-web"
  shape               = "VM.Standard.E4.Flex"

  shape_config {
    ocpus         = 1
    memory_in_gbs = 4
  }

  source_details {
    source_type = "image"
    source_id   = data.oci_core_images.ubuntu.images[0].id
  }

  create_vnic_details {
    subnet_id        = oci_core_subnet.public.id
    assign_public_ip = true
  }

  metadata = {
    ssh_authorized_keys = var.ssh_public_key
  }
}

output "oci_web_public_ip" {
  value = oci_core_instance.web.public_ip
}
```

---

### 8.5. Contoh di Tencent Cloud

**Cara Autentikasi:**
- Environment variables (disarankan): `TENCENTCLOUD_SECRET_ID`, `TENCENTCLOUD_SECRET_KEY`, `TENCENTCLOUD_REGION=ap-jakarta` (atau `ap-singapore`).
- Untuk CI/CD / CVM runner: gunakan **CAM Role** (`assume_role` / OIDC).

**Remote State**: Menggunakan **Tencent Cloud COS (Cloud Object Storage)** melalui built-in `backend "cos"` (mendukung **enkripsi** dan **native locking** bawaan di COS!) atau S3-compatible endpoint.

```hcl
# main.tf (Tencent Cloud: VPC + Subnet + Security Group + CVM Instance)
terraform {
  required_version = ">= 1.10.0"

  required_providers {
    tencentcloud = {
      source  = "tencentcloudstack/tencentcloud"
      version = "~> 1.81"
    }
  }

  # Built-in backend Tencent COS (autentikasi dari TENCENTCLOUD_SECRET_ID/KEY)
  backend "cos" {
    region  = "ap-jakarta"
    bucket  = "mycompany-tfstate-1250000000" # Wajib menyertakan APPID di belakang nama bucket COS
    prefix  = "tencent/web-app"
    encrypt = true
  }
}

provider "tencentcloud" {
  region = "ap-jakarta"
}

data "tencentcloud_images" "ubuntu" {
  image_type = ["PUBLIC_IMAGE"]
  os_name    = "ubuntu"
}

resource "tencentcloud_vpc" "main" {
  name       = "demo-tc-vpc"
  cidr_block = "10.40.0.0/16"
}

resource "tencentcloud_subnet" "public" {
  name              = "demo-tc-subnet"
  vpc_id            = tencentcloud_vpc.main.id
  cidr_block        = "10.40.1.0/24"
  availability_zone = "ap-jakarta-1"
}

resource "tencentcloud_security_group" "web" {
  name        = "demo-tc-web-sg"
  description = "Allow HTTP & HTTPS"
}

resource "tencentcloud_security_group_lite_rule" "web_rules" {
  security_group_id = tencentcloud_security_group.web.id
  ingress = [
    "ACCEPT#0.0.0.0/0#80#TCP",
    "ACCEPT#0.0.0.0/0#443#TCP",
  ]
  egress = [
    "ACCEPT#0.0.0.0/0#ALL#ALL",
  ]
}

resource "tencentcloud_instance" "web" {
  instance_name              = "demo-tc-cvm"
  availability_zone          = "ap-jakarta-1"
  image_id                   = data.tencentcloud_images.ubuntu.images[0].image_id
  instance_type              = "S5.SMALL2"
  system_disk_type           = "CLOUD_PREMIUM"
  system_disk_size           = 50
  vpc_id                     = tencentcloud_vpc.main.id
  subnet_id                  = tencentcloud_subnet.public.id
  orderly_security_groups    = [tencentcloud_security_group.web.id]
  allocate_public_ip         = true
  internet_max_bandwidth_out = 10
  key_ids                    = [var.tc_ssh_key_id]
}

variable "tc_ssh_key_id" {
  type = string
}

output "tencent_web_public_ip" {
  value = tencentcloud_instance.web.public_ip
}
```

---

### 8.6. Contoh di Alibaba Cloud (AliCloud)

**Cara Autentikasi:**
- Environment variables: `ALICLOUD_ACCESS_KEY`, `ALICLOUD_SECRET_KEY`, `ALICLOUD_REGION=ap-southeast-5` (Jakarta) atau `ap-southeast-1` (Singapore).
- Untuk produksi / CI/CD: gunakan **RAM Role / OIDC** (`ALICLOUD_ROLE_ARN` + OIDC token) atau ECS Instance RAM Role.

**Remote State**: Menggunakan built-in `backend "oss"` (Alibaba Cloud Object Storage Service) + **TableStore (OTS)** untuk state locking (`tablestore_endpoint` & `tablestore_table` dengan primary key `LockID` tipe String).

```hcl
# main.tf (Alibaba Cloud: VPC + VSwitch + Security Group + ECS Instance)
terraform {
  required_version = ">= 1.10.0"

  required_providers {
    alicloud = {
      source  = "aliyun/alicloud"
      version = "~> 1.240"
    }
  }

  # Built-in backend Alibaba OSS + TableStore untuk locking
  backend "oss" {
    bucket              = "mycompany-ali-tfstate-prod"
    prefix              = "alicloud/web-app"
    key                 = "terraform.tfstate"
    region              = "ap-southeast-5"
    encrypt             = true
    tablestore_endpoint = "https://tfstate-lock.ap-southeast-5.ots.aliyuncs.com"
    tablestore_table    = "terraform_state_lock"
  }
}

provider "alicloud" {
  region = "ap-southeast-5" # Jakarta
}

data "alicloud_zones" "default" {
  available_disk_category     = "cloud_essd"
  available_resource_creation = "VSwitch"
}

data "alicloud_images" "ubuntu" {
  owners      = "system"
  name_regex  = "^ubuntu_24_04_x64"
  most_recent = true
}

resource "alicloud_vpc" "main" {
  vpc_name   = "demo-ali-vpc"
  cidr_block = "10.50.0.0/16"
}

resource "alicloud_vswitch" "public" {
  vswitch_name = "demo-ali-vsw"
  vpc_id       = alicloud_vpc.main.id
  cidr_block   = "10.50.1.0/24"
  zone_id      = data.alicloud_zones.default.zones[0].id
}

resource "alicloud_security_group" "web" {
  security_group_name = "demo-ali-web-sg"
  vpc_id              = alicloud_vpc.main.id
}

resource "alicloud_security_group_rule" "allow_http" {
  type              = "ingress"
  ip_protocol       = "tcp"
  port_range        = "80/80"
  cidr_ip           = "0.0.0.0/0"
  security_group_id = alicloud_security_group.web.id
}

resource "alicloud_instance" "web" {
  instance_name              = "demo-ali-ecs"
  availability_zone          = data.alicloud_zones.default.zones[0].id
  image_id                   = data.alicloud_images.ubuntu.images[0].id
  instance_type              = "ecs.t6-c1m2.large"
  vswitch_id                 = alicloud_vswitch.public.id
  security_groups            = [alicloud_security_group.web.id]
  system_disk_category       = "cloud_essd"
  internet_max_bandwidth_out = 10
  key_name                   = var.ali_key_pair_name
}

variable "ali_key_pair_name" {
  type = string
}

output "alicloud_web_public_ip" {
  value = alicloud_instance.web.public_ip
}
```

---

### 8.7. Contoh di Huawei Cloud

**Cara Autentikasi:**
- Environment variables: `HW_ACCESS_KEY`, `HW_SECRET_KEY`, `HW_REGION_NAME=ap-southeast-4` (Jakarta) atau `ap-southeast-3` (Singapore).
- Untuk CI/CD / ECS runner di Huawei Cloud: gunakan **IAM Agency**.

**Remote State**: Menggunakan **Huawei Cloud OBS (Object Storage Service)** lewat `backend "s3"` karena OBS kompatibel penuh dengan S3 API. Set `AWS_ACCESS_KEY_ID` = `HW_ACCESS_KEY` dan `AWS_SECRET_ACCESS_KEY` = `HW_SECRET_KEY`.

```hcl
# main.tf (Huawei Cloud: VPC + Subnet + Security Group + ECS Instance)
terraform {
  required_version = ">= 1.10.0"

  required_providers {
    huaweicloud = {
      source  = "huaweicloud/huaweicloud"
      version = "~> 1.70"
    }
  }

  # Remote state di Huawei Cloud OBS (S3-Compatible API + Native Lockfile)
  backend "s3" {
    bucket = "mycompany-hw-tfstate-prod"
    key    = "huaweicloud/web-app/terraform.tfstate"
    region = "ap-southeast-4"

    endpoints = {
      s3 = "https://obs.ap-southeast-4.myhuaweicloud.com"
    }

    use_lockfile                = true
    skip_region_validation      = true
    skip_credentials_validation = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true
  }
}

provider "huaweicloud" {
  region = "ap-southeast-4" # Jakarta
}

data "huaweicloud_availability_zones" "az" {}

data "huaweicloud_images_image" "ubuntu" {
  name        = "Ubuntu 24.04 server 64bit"
  most_recent = true
}

resource "huaweicloud_vpc" "main" {
  name = "demo-hw-vpc"
  cidr = "10.60.0.0/16"
}

resource "huaweicloud_vpc_subnet" "public" {
  name       = "demo-hw-subnet"
  vpc_id     = huaweicloud_vpc.main.id
  cidr       = "10.60.1.0/24"
  gateway_ip = "10.60.1.1"
}

resource "huaweicloud_networking_secgroup" "web" {
  name = "demo-hw-web-sg"
}

resource "huaweicloud_networking_secgroup_rule" "http" {
  security_group_id = huaweicloud_networking_secgroup.web.id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 80
  port_range_max    = 80
  remote_ip_prefix  = "0.0.0.0/0"
}

resource "huaweicloud_compute_instance" "web" {
  name               = "demo-hw-ecs"
  availability_zone  = data.huaweicloud_availability_zones.az.names[0]
  image_id           = data.huaweicloud_images_image.ubuntu.id
  flavor_id          = "s7n.small.1"
  security_group_ids = [huaweicloud_networking_secgroup.web.id]
  key_pair           = var.hw_key_pair_name

  network {
    uuid = huaweicloud_vpc_subnet.public.id
  }
}

resource "huaweicloud_vpc_eip" "web" {
  publicip {
    type = "5_bgp"
  }
  bandwidth {
    name        = "demo-hw-bw"
    size        = 10
    share_type  = "PER"
    charge_mode = "traffic"
  }
}

resource "huaweicloud_compute_eip_associate" "web" {
  public_ip   = huaweicloud_vpc_eip.web.address
  instance_id = huaweicloud_compute_instance.web.id
}

variable "hw_key_pair_name" {
  type = string
}

output "huawei_web_public_ip" {
  value = huaweicloud_vpc_eip.web.address
}
```

---

### 8.8. Contoh di Proxmox VE (On-Premise / Homelab / Private Cloud)

Untuk Proxmox VE, **provider yang direkomendasikan saat ini adalah `bpg/proxmox`** (aktif dikembangkan, mendukung penuh Cloud-Init, LXC, SDN, dan Proxmox 8.x, menggantikan provider lama `telmate/proxmox`).

**Cara Autentikasi:**
- Buat API Token di Proxmox UI (**Datacenter → Permissions → API Tokens**, uncheck *Privilege Separation* atau berikan role yang sesuai).
- Simpan di env var: `PROXMOX_VE_ENDPOINT="https://pve.internal.local:8006/"` dan `PROXMOX_VE_API_TOKEN="terraform@pve!tf-token=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"`.

**Remote State**: Karena on-premise, simpan state di **MinIO (S3-compatible)**, **GitLab-Managed State (`http`)**, atau **PostgreSQL (`pg`)**.

```hcl
# main.tf (Proxmox VE: Clone Ubuntu Cloud-Init VM Template)
terraform {
  required_version = ">= 1.10.0"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.70"
    }
  }

  # Contoh remote state on-prem menggunakan MinIO (atau bisa GitLab HTTP / Postgres)
  backend "s3" {
    bucket                      = "terraform-state"
    key                         = "proxmox/prod-vms/terraform.tfstate"
    region                      = "us-east-1"
    endpoints                   = { s3 = "https://minio.internal.local" }
    use_lockfile                = true
    skip_region_validation      = true
    skip_credentials_validation = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true
    use_path_style              = true
  }
}

provider "proxmox" {
  # Endpoint & api_token otomatis dibaca dari PROXMOX_VE_ENDPOINT & PROXMOX_VE_API_TOKEN
  insecure = true # Set false jika Proxmox memakai sertifikat TLS valid/internal CA

  ssh {
    agent    = true
    username = "root"
  }
}

resource "proxmox_virtual_environment_vm" "web" {
  name      = "web-prod-01"
  node_name = "pve-node-01"
  vm_id     = 201

  # Clone dari VM template Ubuntu Cloud-Init (misal VM ID 9000)
  clone {
    vm_id = 9000
    full  = true
  }

  agent {
    enabled = true # Membutuhkan qemu-guest-agent di dalam template agar Terraform bisa baca IP
  }

  cpu {
    cores = 2
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = 2048
  }

  disk {
    datastore_id = "local-lvm"
    interface    = "scsi0"
    size         = 30
  }

  network_device {
    bridge  = "vmbr0"
    vlan_id = 100
  }

  initialization {
    ip_config {
      ipv4 {
        address = "192.168.100.51/24"
        gateway = "192.168.100.1"
      }
    }

    user_account {
      username = "ubuntu"
      keys     = [var.ssh_public_key]
    }
  }
}

variable "ssh_public_key" {
  type = string
}

output "proxmox_vm_ipv4" {
  value = proxmox_virtual_environment_vm.web.ipv4_addresses
}
```

---

### 8.9. Contoh di VMware vSphere (vCenter / ESXi Enterprise)

**Cara Autentikasi:**
- Environment variables: `VSPHERE_SERVER="vcenter.internal.company.com"`, `VSPHERE_USER="terraform@vsphere.local"`, `VSPHERE_PASSWORD="..."`, `VSPHERE_ALLOW_UNVERIFIED_SSL="false"`.
- **Remote State**: Simpan di **MinIO**, **GitLab-Managed State**, **PostgreSQL**, atau **AWS S3 / Azure Blob** (untuk arsitektur hybrid).

```hcl
# main.tf (VMware vSphere: Clone VM dari Template dengan Guest OS Customization)
terraform {
  required_version = ">= 1.10.0"

  required_providers {
    vsphere = {
      source  = "hashicorp/vsphere"
      version = "~> 2.10"
    }
  }

  backend "http" {} # Contoh pakai GitLab-Managed State (atau ganti ke MinIO/S3/Postgres)
}

provider "vsphere" {
  # Dibaca otomatis dari env VSPHERE_SERVER, VSPHERE_USER, VSPHERE_PASSWORD
  allow_unverified_ssl = false
}

data "vsphere_datacenter" "dc" {
  name = "DC-Jakarta"
}

data "vsphere_datastore" "datastore" {
  name          = "vsanDatastore"
  datacenter_id = data.vsphere_datacenter.dc.id
}

data "vsphere_compute_cluster" "cluster" {
  name          = "Cluster-Prod-01"
  datacenter_id = data.vsphere_datacenter.dc.id
}

data "vsphere_network" "network" {
  name          = "VLAN-100-App"
  datacenter_id = data.vsphere_datacenter.dc.id
}

data "vsphere_virtual_machine" "template" {
  name          = "tpl-ubuntu-2404"
  datacenter_id = data.vsphere_datacenter.dc.id
}

resource "vsphere_virtual_machine" "web" {
  name             = "vm-web-prod-01"
  resource_pool_id = data.vsphere_compute_cluster.cluster.resource_pool_id
  datastore_id     = data.vsphere_datastore.datastore.id
  folder           = "Production/Web"

  num_cpus = 4
  memory   = 8192
  guest_id = data.vsphere_virtual_machine.template.guest_id
  firmware = data.vsphere_virtual_machine.template.firmware

  network_interface {
    network_id   = data.vsphere_network.network.id
    adapter_type = data.vsphere_virtual_machine.template.network_interface_types[0]
  }

  disk {
    label            = "disk0"
    size             = max(data.vsphere_virtual_machine.template.disks[0].size, 50)
    thin_provisioned = data.vsphere_virtual_machine.template.disks[0].thin_provisioned
  }

  clone {
    template_uuid = data.vsphere_virtual_machine.template.id

    customize {
      linux_options {
        host_name = "vm-web-prod-01"
        domain    = "internal.company.com"
      }

      network_interface {
        ipv4_address = "10.100.10.21"
        ipv4_netmask = 24
      }

      ipv4_gateway    = "10.100.10.1"
      dns_server_list = ["10.100.10.2", "10.100.10.3"]
    }
  }
}

output "vsphere_vm_ip" {
  value = vsphere_virtual_machine.web.default_ip_address
}
```

---

### 8.10. Contoh Provider Populer Lainnya (DigitalOcean, Cloudflare, Kubernetes/Helm, Docker)

Salah satu kekuatan terbesar Terraform adalah **multi-provider dalam satu proyek** — misalnya membuat VM di AWS/Proxmox lalu otomatis mendaftarkan DNS di Cloudflare dan men-deploy Helm chart di Kubernetes.

#### A. DigitalOcean (Compute Droplet + Spaces S3-Compatible State)
```hcl
terraform {
  required_providers {
    digitalocean = {
      source  = "digitalocean/digitalocean"
      version = "~> 2.45"
    }
  }
  backend "s3" {
    bucket                      = "mycompany-do-tfstate"
    key                         = "do/web/terraform.tfstate"
    region                      = "us-east-1"
    endpoints                   = { s3 = "https://sgp1.digitaloceanspaces.com" }
    use_lockfile                = true
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_s3_checksum            = true
  }
}

# Set env: DIGITALOCEAN_TOKEN
resource "digitalocean_droplet" "web" {
  name   = "web-sgp-01"
  region = "sgp1"
  size   = "s-1vcpu-1gb"
  image  = "ubuntu-24-04-x64"
}
```

#### B. Cloudflare (DNS Record & Cloudflare R2 sebagai State Backend!)
```hcl
# Cloudflare R2 gratis egress & S3-compatible — cocok banget jadi remote state multi-cloud!
terraform {
  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
  }
  backend "s3" {
    bucket                      = "tfstate-r2"
    key                         = "dns/prod/terraform.tfstate"
    region                      = "auto"
    endpoints                   = { s3 = "https://<CF_ACCOUNT_ID>.r2.cloudflarestorage.com" }
    use_lockfile                = true
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_s3_checksum            = true
  }
}

# Set env: CLOUDFLARE_API_TOKEN
resource "cloudflare_dns_record" "app" {
  zone_id = var.cf_zone_id
  name    = "app.example.com"
  type    = "A"
  content = "203.0.113.10"
  ttl     = 1 # Auto (saat proxied = true)
  proxied = true
}
```

#### C. Kubernetes & Helm (Mengelola Namespace + Install Chart)
```hcl
terraform {
  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.35"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.17"
    }
  }
}

provider "kubernetes" {
  config_path = "~/.kube/config" # Di produksi: isi host, cluster_ca_certificate, token dari output EKS/GKE/AKS
}

provider "helm" {
  kubernetes {
    config_path = "~/.kube/config"
  }
}

resource "kubernetes_namespace" "monitoring" {
  metadata {
    name = "monitoring"
  }
}

resource "helm_release" "ingress_nginx" {
  name             = "ingress-nginx"
  repository       = "https://kubernetes.github.io/ingress-nginx"
  chart            = "ingress-nginx"
  version          = "4.11.3"
  namespace        = "ingress-nginx"
  create_namespace = true
}
```

#### D. Docker (Belajar & Uji Terraform Secara Lokal Tanpa Biaya Cloud!)
```hcl
terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}

provider "docker" {} # Otomatis terhubung ke local Docker socket (/var/run/docker.sock)

resource "docker_image" "nginx" {
  name         = "nginx:alpine"
  keep_locally = false
}

resource "docker_container" "web" {
  name  = "tf-demo-nginx"
  image = docker_image.nginx.image_id

  ports {
    internal = 80
    external = 8080
  }
}
```

> **Referensi Provider Lainnya**: Jelajahi ribuan provider resmi & komunitas (OpenStack, Nutanix, Mikrotik/RouterOS, Vault, Datadog, GitHub, GitLab, PostgreSQL, MongoDB Atlas, Tailscale, dll.) di [Terraform Registry](https://registry.terraform.io/browse/providers).

---

## 9. Use Case CI/CD (GitLab, GitHub, Jenkins) & Alternatif State Backend

Ketika Terraform dijalankan di pipeline CI/CD (**GitLab CI, GitHub Actions, Jenkins**), setiap job biasanya berjalan di **runner/container ephemeral** (bersih dari nol lalu dihapus setelah job selesai). Karena itu, **state TIDAK BOLEH disimpan lokal di workspace runner**, melainkan **harus disimpan di Remote State Backend** yang persisten dan mendukung locking.

---

### 9.1. Use Case: GitLab CI/CD

#### Bagaimana State Dikelola di GitLab?

GitLab punya **keunggulan unik**: selain bisa memakai Cloud Storage (S3/GCS/Azure/OCI), GitLab menyediakan **GitLab-Managed Terraform State** bawaan!

- **Opsi 1 — GitLab-Managed Terraform State (Alternatif Tanpa Cloud Storage!)**:
  - Menggunakan `backend "http"` standar Terraform yang mengarah ke API proyek GitLab Anda.
  - **Kelebihan**: **Tidak perlu membuat bucket S3/GCS/Azure**, gratis (termasuk di GitLab Free & Self-Hosted), sudah dilengkapi **enkripsi at-rest**, **versioning**, **state locking otomatis**, RBAC mengikuti role proyek GitLab (Maintainer/Developer), dan ada menu UI **Operate → Terraform states** langsung di GitLab!
  - **Cocok untuk**: Tim yang sudah memakai GitLab (SaaS atau Self-Hosted/On-Premise), multi-cloud, atau ingin setup super cepat tanpa mengelola infrastruktur backend terpisah.
- **Opsi 2 — Cloud Storage (AWS S3 / GCS / Azure / OCI)**:
  - Tetap disarankan jika standar keamanan perusahaan mewajibkan seluruh state berada di akun cloud/KMS internal (dan gunakan **GitLab OIDC `id_tokens`** untuk autentikasi ke AWS/GCP/Azure tanpa static secret).

#### Contoh Setup GitLab-Managed Terraform State + `.gitlab-ci.yml`

**1. Di `backend.tf` (kosongkan parameter karena disuntikkan via `-backend-config` di CI):**
```hcl
terraform {
  backend "http" {}
}
```

**2. Di `.gitlab-ci.yml`:**
```yaml
stages:
  - validate
  - plan
  - apply

variables:
  TF_ROOT: ${CI_PROJECT_DIR}/infra/prod
  TF_STATE_NAME: prod-network
  TF_ADDRESS: ${CI_API_V4_URL}/projects/${CI_PROJECT_ID}/terraform/state/${TF_STATE_NAME}
  TF_IN_AUTOMATION: "true"

# Template dasar agar DRY
.terraform_base:
  image:
    name: hashicorp/terraform:1.10
    entrypoint: [""]
  before_script:
    - cd ${TF_ROOT}
    - >
      terraform init
      -backend-config="address=${TF_ADDRESS}"
      -backend-config="lock_address=${TF_ADDRESS}/lock"
      -backend-config="unlock_address=${TF_ADDRESS}/lock"
      -backend-config="username=gitlab-ci-token"
      -backend-config="password=${CI_JOB_TOKEN}"
      -backend-config="lock_method=POST"
      -backend-config="unlock_method=DELETE"
      -backend-config="retry_wait_min=5"

validate:
  extends: .terraform_base
  stage: validate
  script:
    - terraform fmt -check -recursive
    - terraform validate

plan:
  extends: .terraform_base
  stage: plan
  script:
    - terraform plan -out=tfplan
    # Konversi plan ke format JSON agar muncul di widget Merge Request GitLab!
    - terraform show -json tfplan > plan.json
  artifacts:
    paths:
      - ${TF_ROOT}/tfplan
    reports:
      terraform: ${TF_ROOT}/plan.json
    expire_in: 1 day

apply:
  extends: .terraform_base
  stage: apply
  dependencies:
    - plan
  script:
    - terraform apply -auto-approve tfplan
  # Hanya jalan di branch main dan butuh klik tombol manual (approval)
  rules:
    - if: '$CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH'
      when: manual
  # Mencegah 2 job apply berjalan paralel pada state yang sama
  resource_group: ${TF_STATE_NAME}
```

> **Tips Keamanan Artifact**: File `tfplan` dapat berisi nilai sensitif. Pastikan `expire_in` pendek, repo private, dan jika memakai GitLab Self-Hosted, enkripsi object storage artifact GitLab.

---

### 9.2. Use Case: GitHub Actions

#### Bagaimana State Dikelola di GitHub?

GitHub **TIDAK** memiliki fitur built-in Terraform State Backend seperti GitLab. Oleh karena itu, Anda wajib menggunakan salah satu dari:
1. **Cloud Storage Backend** (AWS S3, GCS, Azure Blob, OCI Object Storage) — **paling umum**.
2. **HCP Terraform (Terraform Cloud)** — sangat rapi terintegrasi dengan PR GitHub.
3. **Self-hosted / Alternatif** (MinIO, PostgreSQL, Consul, atau orchestrator seperti **Atlantis** / **Spacelift**).

#### Best Practice GitHub Actions untuk Terraform
- **Autentikasi Tanpa Static Key**: Gunakan **GitHub OIDC (`id-token: write`)** untuk assume AWS IAM Role / GCP Workload Identity / Azure Federated Identity.
- **Mencegah Race Condition**: Gunakan blok `concurrency:` di workflow agar tidak ada dua `apply` paralel di environment yang sama.
- **Approval Gate**: Gunakan **GitHub Environments** (misal environment `production` dengan *Required Reviewers*) sebelum job `apply` dieksekusi.

#### Contoh Lengkap `.github/workflows/terraform.yml` (dengan AWS OIDC + S3 Backend)

```yaml
name: Terraform Prod

on:
  pull_request:
    branches: [main]
    paths: ["infra/prod/**"]
  push:
    branches: [main]
    paths: ["infra/prod/**"]

permissions:
  id-token: write       # Wajib untuk AWS/GCP/Azure OIDC
  contents: read
  pull-requests: write  # Untuk memposting hasil plan ke komentar PR

# Mencegah eksekusi paralel pada state yang sama
concurrency:
  group: terraform-prod
  cancel-in-progress: false # JANGAN cancel terraform apply yang sedang berjalan!

defaults:
  run:
    working-directory: infra/prod

jobs:
  plan:
    name: Terraform Plan
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      # Login ke AWS via OIDC (tanpa AWS_ACCESS_KEY_ID / SECRET permanen)
      - name: Configure AWS Credentials (OIDC)
        uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: arn:aws:iam::123456789012:role/github-actions-terraform-prod
          aws-region: ap-southeast-1

      - name: Setup Terraform
        uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: 1.10.5

      - name: Terraform Format Check
        run: terraform fmt -check -recursive

      - name: Terraform Init
        run: terraform init

      - name: Terraform Validate
        run: terraform validate

      - name: Terraform Plan
        id: plan
        run: terraform plan -no-color -out=tfplan
        continue-on-error: true

      # Posting ringkasan plan ke Pull Request agar mudah di-review
      - name: Comment Plan on PR
        if: github.event_name == 'pull_request'
        uses: actions/github-script@v7
        with:
          script: |
            const output = `#### Terraform Plan \`${{ steps.plan.outcome }}\`
            <details><summary>Show Plan</summary>

            \`\`\`hcl
            ${{ steps.plan.outputs.stdout }}
            \`\`\`
            </details>`;
            github.rest.issues.createComment({
              issue_number: context.issue.number,
              owner: context.repo.owner,
              repo: context.repo.repo,
              body: output
            });

      - name: Fail if Plan Failed
        if: steps.plan.outcome == 'failure'
        run: exit 1

  apply:
    name: Terraform Apply
    runs-on: ubuntu-latest
    needs: plan
    if: github.ref == 'refs/heads/main' && github.event_name == 'push'
    environment: production # Konfigurasikan "Required reviewers" di Settings -> Environments!
    steps:
      - uses: actions/checkout@v4

      - name: Configure AWS Credentials (OIDC)
        uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: arn:aws:iam::123456789012:role/github-actions-terraform-prod
          aws-region: ap-southeast-1

      - name: Setup Terraform
        uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: 1.10.5

      - name: Terraform Init & Apply
        run: |
          terraform init
          terraform apply -auto-approve
```

---

### 9.3. Use Case: Jenkins

#### Bagaimana State Dikelola di Jenkins?

Sama seperti GitHub, **Jenkins TIDAK memiliki built-in Terraform state backend**.
- **PERINGATAN**: **Jangan pernah** mengandalkan local `terraform.tfstate` di folder workspace Jenkins (`/var/jenkins_home/workspace/...`) karena:
  - Agent Jenkins sering bersifat *ephemeral* (Docker/Kubernetes pod), sehingga state langsung hilang setelah build selesai.
  - Jika job pindah ke node agent lain, state tidak ditemukan → Terraform akan membuat resource duplikat!
- **Solusi State untuk Jenkins**:
  - **Jika deploy ke Public Cloud**: Gunakan **Cloud Storage** (AWS S3, GCS, Azure Blob, OCI Object Storage).
  - **Jika lingkungan On-Premise / Air-Gapped / Hybrid**: Gunakan **MinIO** (S3-compatible on-prem), **PostgreSQL (`pg` backend)**, **HashiCorp Consul**, atau **HCP Terraform**.
- **Autentikasi Aman di Jenkins**:
  - Jika Jenkins Agent jalan di AWS EC2/EKS → gunakan **IAM Instance Profile / IRSA**.
  - Jika di GCP GKE/GCE → gunakan **Workload Identity**.
  - Jika di on-prem → simpan secret di **HashiCorp Vault** (Jenkins Vault Plugin) atau **Jenkins Credentials** (berbasis secret text/file, jangan hardcode di `Jenkinsfile`).

#### Contoh Lengkap `Jenkinsfile` (Declarative Pipeline)

```groovy
pipeline {
    agent any // Atau agent { docker { image 'hashicorp/terraform:1.10' } }

    options {
        // Mencegah 2 build jalan paralel pada repo/state yang sama
        disableConcurrentBuilds()
        timestamps()
        ansiColor('xterm')
    }

    environment {
        TF_IN_AUTOMATION = 'true'
        TF_DIR           = 'infra/prod'
        // Contoh mengambil credential dari Jenkins Credentials Store
        // (Lebih aman lagi jika agent memakai IAM Role / Workload Identity)
        AWS_ACCESS_KEY_ID     = credentials('aws-tf-access-key')
        AWS_SECRET_ACCESS_KEY = credentials('aws-tf-secret-key')
        AWS_DEFAULT_REGION    = 'ap-southeast-1'
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }

        stage('Init & Validate') {
            steps {
                dir("${TF_DIR}") {
                    sh '''
                        terraform fmt -check -recursive
                        terraform init -input=false
                        terraform validate
                    '''
                }
            }
        }

        stage('Plan') {
            steps {
                dir("${TF_DIR}") {
                    sh 'terraform plan -input=false -out=tfplan'
                }
            }
        }

        stage('Manual Approval') {
            when {
                branch 'main'
            }
            steps {
                timeout(time: 30, unit: 'MINUTES') {
                    input message: 'Lanjutkan Terraform Apply ke Production?',
                          ok: 'Approve & Apply',
                          submitter: 'devops-leads,platform-admins'
                }
            }
        }

        stage('Apply') {
            when {
                branch 'main'
            }
            steps {
                dir("${TF_DIR}") {
                    sh 'terraform apply -input=false -auto-approve tfplan'
                }
            }
        }
    }

    post {
        always {
            // Hapus file plan sensitif dan cache lokal setelah build selesai
            dir("${TF_DIR}") {
                sh 'rm -f tfplan'
            }
        }
    }
}
```

---

### 9.4. Alternatif Penyimpanan State Selain Public Cloud Storage

Tidak semua tim wajib memakai AWS S3 / GCS / Azure Blob / OCI Object Storage. Jika Anda berada di lingkungan **on-premise**, **multi-cloud**, atau ingin **zero storage setup**, berikut alternatif backend state yang resmi didukung Terraform:

#### 1. GitLab-Managed Terraform State (`backend "http"`)
- **Cara kerja**: State disimpan langsung di server GitLab (SaaS maupun Self-Hosted) via HTTP REST API.
- **Locking & Versioning**: Ya (bawaan otomatis).
- **Kapan dipilih**: Jika organisasi Anda sudah menggunakan GitLab sebagai Git + CI/CD.

#### 2. HCP Terraform (Terraform Cloud / Enterprise)
- **Cara kerja**: Platform SaaS/Enterprise resmi HashiCorp (`cloud {}` block).
- **Locking & Versioning**: Ya + remote execution + drift detection + policy-as-code (Sentinel/OPA) + private module registry.
- **Kapan dipilih**: Ingin solusi *all-in-one* tanpa merawat bucket, locking, atau runner CI sendiri.

#### 3. Self-Hosted S3-Compatible Storage (**MinIO** / Ceph RGW / Garage)
Sangat populer untuk **Jenkins / On-Premise / Kubernetes / Bare-Metal** karena tetap memakai `backend "s3"` standar (termasuk versioning & native lockfile).

```hcl
terraform {
  backend "s3" {
    bucket = "terraform-state"
    key    = "onprem/k8s-cluster/terraform.tfstate"
    region = "us-east-1" # Dummy region (wajib diisi oleh schema s3 backend)

    endpoints = {
      s3 = "https://minio.internal.company.com"
    }

    use_lockfile                = true
    skip_credentials_validation = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true
    use_path_style              = true
  }
}
```

#### 4. PostgreSQL Backend (`backend "pg"`)
Menyimpan state di tabel database PostgreSQL dan menggunakan **PostgreSQL Advisory Locks** untuk state locking.

```hcl
terraform {
  backend "pg" {
    conn_str    = "postgres://tf_user:secret@pg-infra.internal:5432/terraform_state?sslmode=require"
    schema_name = "prod_network"
  }
}
```
> **Tips**: Jangan hardcode password di `conn_str`; kirim lewat environment variable `PG_CONN_STR` atau `-backend-config`. Pastikan PostgreSQL sudah dibackup rutin (Point-in-Time Recovery) karena backend `pg` tidak memiliki object versioning otomatis seperti S3.

#### 5. HashiCorp Consul (`backend "consul"`)
Menyimpan state di Consul KV store dan menggunakan Consul Sessions untuk locking. Cocok jika infrastruktur on-premise Anda sudah memiliki cluster Consul HA.

```hcl
terraform {
  backend "consul" {
    address = "consul.internal.company.com:8500"
    scheme  = "https"
    path    = "terraform/prod/network"
    lock    = true
  }
}
```

#### 6. Kubernetes Secret (`backend "kubernetes"`) — *Hanya untuk State Kecil!*
Menyimpan state di Kubernetes Secret (mendukung locking via Lease). **Catatan penting**: Kubernetes Secret memiliki batas ukuran **1 MB** (etcd limit), sehingga **hanya cocok untuk state sangat kecil** (misal bootstrap cluster), tidak disarankan untuk skala besar.

#### 7. Bonus: Orchestrator Khusus Terraform (TACOS)
Untuk skala tim besar yang memakai GitHub/GitLab/Bitbucket, banyak perusahaan menambahkan tool orchestrator di atas Remote State:
- **Atlantis** (Open-Source, self-hosted): Menjalankan `terraform plan` & `apply` langsung melalui komentar Pull Request (`atlantis plan`, `atlantis apply`) dengan project-level locking. State tetap disimpan di S3/GCS/Azure/MinIO.
- **Spacelift / env0 / Scalr**: Alternatif komersial setara HCP Terraform dengan dukungan Terraform, OpenTofu, Terragrunt, Ansible, dan drift detection.

---

### 9.5. Tabel Perbandingan Pemilihan State Backend

| Backend State | State Locking | Versioning / Recovery | Biaya & Effort Setup | Paling Cocok Untuk |
| :--- | :--- | :--- | :--- | :--- |
| **AWS S3 (`use_lockfile`)** | Ya (Native) | Ya (S3 Versioning) | Sangat murah, setup ringan | Infrastruktur AWS / Multi-cloud dengan GitHub Actions / Jenkins / GitLab |
| **GCP Cloud Storage (GCS)** | Ya (Native) | Ya (Object Versioning) | Sangat murah, setup ringan | Infrastruktur GCP (native WIF auth) |
| **Azure Blob (`azurerm`)** | Ya (Native Lease) | Ya (Blob Versioning + Soft Delete) | Sangat murah, setup ringan | Infrastruktur Azure (native Entra ID RBAC) |
| **OCI Object Storage (`s3`)** | Ya (`use_lockfile`) | Ya (Object Versioning) | Sangat murah, setup ringan | Infrastruktur OCI (via S3-compatible endpoint) |
| **Tencent Cloud COS (`cos`)** | Ya (Native) | Ya (COS Versioning) | Sangat murah, built-in backend | Infrastruktur Tencent Cloud |
| **Alibaba Cloud OSS (`oss`)** | Ya (via TableStore) | Ya (OSS Versioning) | Murah (butuh OSS + TableStore) | Infrastruktur Alibaba Cloud |
| **Huawei Cloud OBS (`s3`)** | Ya (`use_lockfile`) | Ya (OBS Versioning) | Sangat murah, setup ringan | Infrastruktur Huawei Cloud (S3-compatible) |
| **Cloudflare R2 / DO Spaces (`s3`)** | Ya (`use_lockfile`) | Ya (Versioning) | Sangat murah / zero egress (R2) | Multi-cloud / proyek ringan / DNS Cloudflare |
| **GitLab-Managed State (`http`)** | Ya (Native) | Ya (Built-in UI & API) | Gratis di GitLab, **nol setup bucket** | Pengguna GitLab CI (SaaS maupun Self-Hosted) |
| **HCP Terraform** | Ya (Native) | Ya (Built-in History) | Gratis (kuota kecil) / Berbayar per resource | Tim yang ingin managed state + remote runner + policy UI |
| **MinIO (Self-Hosted S3)** | Ya (`use_lockfile`) | Ya (MinIO Versioning) | Self-hosted (butuh rawat cluster MinIO) | On-premise, air-gapped, Jenkins internal |
| **PostgreSQL (`pg`)** | Ya (Advisory Lock) | Tidak native (andalkan backup DB/PITR) | Pakai DB existing | On-premise yang sudah punya Postgres HA |
| **Consul (`consul`)** | Ya (Session Lock) | Tidak native (andalkan snapshot Consul) | Pakai cluster Consul existing | On-premise yang sudah memakai ekosistem HashiCorp Consul |


---

## 10. Penjelasan Mendalam: Terraform Module (Fungsi, Use Case, Contoh & Best Practices)

### 10.1. Apa Itu Terraform Module & Untuk Apa?

**Terraform Module** adalah **kumpulan file `.tf` di dalam satu direktori** yang dibungkus menjadi satu paket komponen infrastruktur yang dapat digunakan ulang (*reusable*). Secara konsep, module di Terraform sama persis seperti **fungsi / class / library** dalam pemrograman:
- **`variables.tf`** = Parameter input fungsi.
- **`main.tf`** = Logika/isi resource yang dibuat di dalam fungsi.
- **`outputs.tf`** = Nilai balik (*return value*) yang bisa dipakai pemanggilnya.

#### Root Module vs Child Module

```text
live/prod/                        <-- ROOT MODULE (tempat Anda menjalankan `terraform apply`)
├── main.tf                       (memanggil child modules di bawah)
├── backend.tf
├── providers.tf
└── terraform.tfvars
       │
       ├──► modules/vpc/          <-- CHILD MODULE (dipanggil oleh root module)
       ├──► modules/rds/          <-- CHILD MODULE
       └──► git::https://...      <-- REMOTE CHILD MODULE (dari Git / Registry)
```

- **Root Module**: Direktori utama tempat Anda menjalankan perintah `terraform init/plan/apply`. Setiap proyek Terraform sebenarnya sudah merupakan sebuah Root Module.
- **Child Module**: Module lain yang dipanggil oleh Root Module (atau oleh Child Module lain) menggunakan blok `module "<nama>" { source = "..." }`.

#### 5 Tujuan Utama Menggunakan Module

1. **DRY (Don't Repeat Yourself)**: Menulis definisi VPC + Subnet + Route Table + NAT + Security Group cukup **sekali**, lalu dipakai ulang di `dev`, `staging`, `prod`, dan proyek lain.
2. **Standardisasi & Guardrails Keamanan (*Golden Modules*)**: Tim Platform/Security bisa membakukan standar perusahaan di dalam module (misalnya setiap bucket S3 otomatis terenkripsi KMS, versioning aktif, dan *Block Public Access* aktif), sehingga tim aplikasi tidak bisa lupa mengamankannya.
3. **Abstraksi Kompleksitas**: Membuat cluster EKS/GKE atau VPC production-ready bisa membutuhkan 15–30 resource yang saling terkait. Dengan module, tim lain cukup mengisi 5–6 variabel sederhana.
4. **Konsistensi Antar Environment**: Mencegah *configuration drift* arsitektur antara `dev` dan `prod` (keduanya memakai cetak biru yang sama, hanya beda ukuran/skala).
5. **Versioning & Rollout Terkontrol**: Module yang disimpan di Git/Registry bisa diberi tag versi (`v1.0.0`, `v1.1.0`, `v2.0.0`). Environment `dev` bisa menguji `v2.0.0` terlebih dahulu sementara `prod` tetap aman di `v1.1.0`.

---

### 10.2. Sumber Module (`source`) yang Didukung Terraform

| Jenis Sumber | Contoh Sintaks `source` | Kapan Digunakan |
| :--- | :--- | :--- |
| **Local Path** | `source = "../../modules/secure-s3"` | Monorepo internal; perubahan langsung terasa tanpa perlu rilis tag Git. |
| **Terraform Registry (Publik)** | `source = "terraform-aws-modules/vpc/aws"` + `version = "5.16.0"` | Menggunakan module open-source teruji dari komunitas/vendor resmi. |
| **Git Repository (HTTPS / SSH)** | `source = "git::ssh://git@github.com/myorg/tf-modules.git//modules/s3?ref=v1.2.0"` | Berbagi module privat lintas repo dalam perusahaan (perhatikan `//` untuk menunjuk subfolder dan `?ref=` untuk pin tag/commit!). |
| **Private Registry** | `source = "app.terraform.io/myorg/vpc/aws"` + `version = "~> 2.0"` | Organisasi memakai HCP Terraform, GitLab Terraform Module Registry, atau Artifactory. |
| **Cloud Storage (S3 / GCS)** | `source = "s3::https://s3-ap-southeast-1.amazonaws.com/mybucket/mod.zip"` | Distribusi artefak module dalam lingkungan tertutup/air-gapped. |

---

### 10.3. Use Case Nyata Penggunaan Module di Produksi

#### Use Case 1: Multi-Environment (`dev`, `staging`, `prod`) Tanpa Copy-Paste
Satu folder `modules/app-stack/` dipanggil oleh tiga folder environment berbeda:
- `live/dev/main.tf` → `instance_type = "t3.micro"`, `multi_az = false`
- `live/prod/main.tf` → `instance_type = "m6i.large"`, `multi_az = true`, `enable_backup = true`

Jika ada peningkatan keamanan (misal menambahkan enkripsi disk atau log audit), cukup edit **1 tempat** di `modules/app-stack/` lalu roll out bertahap dari `dev` → `staging` → `prod`.

#### Use Case 2: Golden Module (Compliance & Security by Default)
Tim Security membuat module `modules/secure-s3-bucket` di mana `block_public_acls`, `ignore_public_acls`, `restrict_public_buckets`, `versioning`, dan `server_side_encryption` **terpasang otomatis secara default**. Developer cukup memanggil module dengan nama bucket tanpa harus menghafal 6 resource pengaman S3.

#### Use Case 3: Multi-Team / Microservices Platform
Perusahaan memiliki 30 microservice. Alih-alih 30 tim menulis ulang konfigurasi IAM Role + Security Group + Target Group + Auto Scaling + CloudWatch Alarm, Tim Platform menyediakan 1 module `service-workload` versi `v1.4.0`. Setiap tim aplikasi hanya memanggil module tersebut dengan 10 baris kode HCL.

#### Use Case 4: Membuat Banyak Instance dari Module yang Sama dengan `for_each`
Satu module `secure-s3-bucket` dipanggil untuk membuat 4 bucket sekaligus (`logs`, `assets`, `backups`, `exports`) menggunakan `for_each`, sehingga rapi dan mudah ditambah/dikurangi.

---

### 10.4. Contoh Lengkap 1: Membuat & Memakai Custom Local Module (*Golden S3 Bucket*)

#### Struktur Folder
```text
project/
├── modules/
│   └── secure-s3-bucket/       # <-- Child Module
│       ├── versions.tf
│       ├── variables.tf
│       ├── main.tf
│       └── outputs.tf
└── live/
    ├── dev/
    │   └── main.tf             # <-- Root Module Dev
    └── prod/
        └── main.tf             # <-- Root Module Prod
```

#### Isi Child Module (`modules/secure-s3-bucket/`)

**1. `modules/secure-s3-bucket/versions.tf`**
```hcl
# Child module hanya mendeklarasikan required_providers (JANGAN taruh blok `provider "aws" {}` di sini!)
terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}
```

**2. `modules/secure-s3-bucket/variables.tf`**
```hcl
variable "bucket_name" {
  description = "Nama unik global S3 bucket"
  type        = string
}

variable "enable_versioning" {
  description = "Aktifkan object versioning"
  type        = bool
  default     = true
}

variable "kms_key_arn" {
  description = "ARN KMS key untuk enkripsi (jika null, otomatis pakai AES256)"
  type        = string
  default     = null
}

variable "retention_days" {
  description = "Jumlah hari sebelum objek lama otomatis dihapus (null = simpan selamanya)"
  type        = number
  default     = null
}

variable "tags" {
  description = "Tag tambahan untuk bucket"
  type        = map(string)
  default     = {}
}
```

**3. `modules/secure-s3-bucket/main.tf`**
```hcl
resource "aws_s3_bucket" "this" {
  bucket = var.bucket_name
  tags   = var.tags
}

# Guardrail keamanan wajib: SELALU blokir akses publik!
resource "aws_s3_bucket_public_access_block" "this" {
  bucket = aws_s3_bucket.this.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Guardrail keamanan wajib: SELALU aktifkan enkripsi at-rest!
resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = var.kms_key_arn != null ? "aws:kms" : "AES256"
      kms_master_key_id = var.kms_key_arn
    }
  }
}

resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id

  versioning_configuration {
    status = var.enable_versioning ? "Enabled" : "Suspended"
  }
}

# Lifecycle opsional (hanya dibuat jika retention_days diisi)
resource "aws_s3_bucket_lifecycle_configuration" "this" {
  count  = var.retention_days != null ? 1 : 0
  bucket = aws_s3_bucket.this.id

  rule {
    id     = "expire-old-objects"
    status = "Enabled"
    expiration {
      days = var.retention_days
    }
  }
}
```

**4. `modules/secure-s3-bucket/outputs.tf`**
```hcl
output "bucket_id" {
  description = "Nama/ID S3 bucket"
  value       = aws_s3_bucket.this.id
}

output "bucket_arn" {
  description = "ARN S3 bucket"
  value       = aws_s3_bucket.this.arn
}
```

#### Cara Memanggil Module di Root Module (`live/prod/main.tf`)

```hcl
# Contoh A: Pemanggilan tunggal
module "app_assets_bucket" {
  source = "../../modules/secure-s3-bucket"

  bucket_name       = "mycompany-app-assets-prod"
  enable_versioning = true
  retention_days    = 365
  tags              = { Environment = "prod", Team = "backend" }
}

# Contoh B: Memanggil 1 module untuk banyak bucket sekaligus dengan `for_each`!
locals {
  buckets = {
    logs    = { retention = 90, versioning = false }
    backups = { retention = 365, versioning = true }
    exports = { retention = 30, versioning = false }
  }
}

module "platform_buckets" {
  for_each = local.buckets
  source   = "../../modules/secure-s3-bucket"

  bucket_name       = "mycompany-${each.key}-prod"
  enable_versioning = each.value.versioning
  retention_days    = each.value.retention
  tags              = { Environment = "prod", Purpose = each.key }
}

# Mengakses output dari module tunggal & module for_each
output "assets_bucket_arn" {
  value = module.app_assets_bucket.bucket_arn
}

output "all_platform_bucket_arns" {
  value = { for k, m in module.platform_buckets : k => m.bucket_arn }
}
```

---

### 10.5. Contoh Lengkap 2: Module Composition & Passing `providers` (Multi-Region)

**Module Composition** adalah pola menyambungkan **output dari satu module menjadi input bagi module lainnya** (bukan menumpuk module di dalam module terlalu dalam):

```hcl
provider "aws" {
  region = "ap-southeast-1"
}

provider "aws" {
  alias  = "dr_region"
  region = "ap-northeast-1"
}

# 1. Panggil module VPC dari Terraform Registry (wajib pin `version`)
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "5.16.0"

  name            = "prod-vpc"
  cidr            = "10.0.0.0/16"
  azs             = ["ap-southeast-1a", "ap-southeast-1b"]
  private_subnets = ["10.0.1.0/24", "10.0.2.0/24"]
  public_subnets  = ["10.0.101.0/24", "10.0.102.0/24"]
}

# 2. Panggil module Privat dari Git Repo, terima output dari module.vpc
module "app_service" {
  source = "git::ssh://git@github.com/myorg/terraform-modules.git//modules/ecs-service?ref=v1.3.0"

  vpc_id     = module.vpc.vpc_id           # <-- Composition: output vpc -> input app_service
  subnet_ids = module.vpc.private_subnets
  image      = "123456789012.dkr.ecr.ap-southeast-1.amazonaws.com/api:1.4.2"
}

# 3. Passing provider alias eksplisit untuk membuat bucket backup di region Disaster Recovery
module "dr_backup_bucket" {
  source = "../../modules/secure-s3-bucket"

  providers = {
    aws = aws.dr_region
  }

  bucket_name = "mycompany-dr-backups-tokyo"
}
```

---

### 10.6. Best Practices & Anti-Patterns Terraform Module

| Praktik | Lakukan (DO) | Hindari (DON'T) |
| :--- | :--- | :--- |
| **Ukuran & Fokus** | Bungkus resource yang *secara logis selalu dibuat bersama* (misal VPC + Subnets + RT, atau S3 + Encryption + Public Access Block). | Membuat **"thin wrapper"** yang hanya membungkus 1 resource tanpa nilai tambah/guardrail (hanya menambah boilerplate!). |
| **Blok `provider {}`** | Konfigurasikan blok `provider "aws" {}` hanya di **Root Module**; child module mewarisi provider atau menerima via `providers = { ... }`. | Menaruh blok `provider "aws" { region = ... }` di dalam Child Module (membuat module **tidak bisa** dipakai dengan `count`, `for_each`, atau `depends_on`!). |
| **Kedalaman Nesting** | Jaga struktur tetap datar (*flat composition*): Root memanggil `module.network` lalu melempar output-nya ke `module.compute`. | Menumpuk module terlalu dalam (A panggil B panggil C panggil D) karena sulit di-debug dan sulit diubah. |
| **Versioning** | Selalu pin versi pada module Registry (`version = "5.16.0"`) dan Git (`?ref=v1.2.0` atau commit SHA). | Memakai `?ref=main` di production — satu commit di repo module bisa langsung merusak `prod`! |
| **Refactoring ke Module** | Gunakan blok **`moved {}`** saat memindahkan resource yang sudah hidup dari Root ke dalam Module agar **tidak di-destroy & recreate**. | Langsung pindahkan kode resource ke dalam folder `modules/` tanpa `moved {}` atau `terraform state mv`! |
| **Dokumentasi** | Sertakan `README.md` (bisa auto-generate pakai tool **`terraform-docs`**) dan folder `examples/` di dalam repo module. | Membuat puluhan variabel tanpa `description` dan tanpa `validation`. |
