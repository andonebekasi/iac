# Panduan Lengkap OpenTofu: Penggunaan, Fitur Eksklusif, CLI Cheatsheet, State Encryption, Migrasi dari Terraform, CI/CD & Troubleshooting

Panduan komprehensif mengenai **OpenTofu** — Infrastructure as Code (IaC) **100% Open-Source** di bawah **Linux Foundation / CNCF** yang menjadi *drop-in replacement* dari Terraform, dilengkapi penjelasan fitur eksklusif (*Client-Side State Encryption*, *Early Evaluation*, *Provider `for_each`*, `-exclude`, `enabled`, *OCI Registry*), perbandingan dengan Terraform, panduan migrasi, CI/CD, security scanning, cheatsheet CLI, dan troubleshooting.

---

## Daftar Isi

1. [Pengenalan OpenTofu & Sejarahnya](#1-pengenalan-opentofu--sejarahnya)
2. [Perbedaan OpenTofu vs Terraform](#2-perbedaan-opentofu-vs-terraform)
3. [Sejarah Versi & Update Fitur OpenTofu (1.6 s/d 1.13)](#3-sejarah-versi--update-fitur-opentofu-16-sd-113)
4. [Fitur Unggulan OpenTofu & Contoh Implementasi](#4-fitur-unggulan-opentofu--contoh-implementasi)
5. [Remote State & Kolaborasi Tim di OpenTofu](#5-remote-state--kolaborasi-tim-di-opentofu)
6. [Cara Migrasi Aman dari Terraform ke OpenTofu](#6-cara-migrasi-aman-dari-terraform-ke-opentofu)
7. [Use Case CI/CD (GitHub Actions, GitLab CI, Jenkins) & Security VA](#7-use-case-cicd-github-actions-gitlab-ci-jenkins--security-va)
8. [Cheatsheet Cepat CLI `tofu`](#8-cheatsheet-cepat-cli-tofu)
9. [Troubleshooting Masalah Umum OpenTofu](#9-troubleshooting-masalah-umum-opentofu)

---

## 1. Pengenalan OpenTofu & Sejarahnya

**OpenTofu** adalah fork **open-source murni (lisensi MPL 2.0)** dari Terraform yang dimulai pada tahun 2023 setelah HashiCorp mengubah lisensi Terraform dari MPL 2.0 menjadi BSL 1.1 (*Business Source License*). Proyek ini kini dikelola secara netral oleh komunitas di bawah **Linux Foundation** dan **CNCF (Cloud Native Computing Foundation)**.

**Kenapa Banyak Tim Memilih OpenTofu?**
- **Lisensi Open-Source Sejati (MPL 2.0)**: Tidak ada risiko perubahan lisensi sepihak dari satu vendor; bebas dipakai untuk kebutuhan internal, komersial, maupun produk SaaS.
- **Drop-in Replacement**: Menggunakan bahasa **HCL**, file `*.tf`, struktur state, environment variables (`TF_VAR_*`, `TF_LOG`), dan ribuan provider yang sama (AWS, GCP, Azure, OCI, Proxmox, Kubernetes, dll.) melalui **`registry.opentofu.org`**.
- **Fitur Komunitas yang Cepat Dirilis**: Menghadirkan fitur yang bertahun-tahun diminta pengguna Terraform, seperti **Client-Side State Encryption**, **`for_each` pada `provider`**, **Early Evaluation di `backend`**, flag **`-exclude`**, dan meta-argument **`enabled`**.

---

## 2. Perbedaan OpenTofu vs Terraform

| Dimensi | OpenTofu (`tofu`) | Terraform (`terraform`) |
| :--- | :--- | :--- |
| **Pengelola & Tata Kelola** | Linux Foundation / CNCF (Community-driven) | HashiCorp / IBM (Vendor-driven) |
| **Lisensi** | **MPL 2.0** (OSI-approved Open Source) | **BSL 1.1** (Source-available; gratis internal, larang SaaS pesaing) |
| **CLI Binary** | `tofu` | `terraform` |
| **Registry Default** | `registry.opentofu.org` (mirror terbuka dari provider & module) | `registry.terraform.io` |
| **Client-Side State Encryption** | **Ya (Native sejak v1.7)** — enkripsi di sisi klien sebelum dikirim ke S3/GCS/GitLab! | Tidak ada built-in (bergantung enkripsi sisi storage/HCP) |
| **Variabel di Blok `backend {}`** | **Ya (Early Evaluation sejak v1.8)** | Tidak (harus pakai `-backend-config` partial config) |
| **`for_each` pada `provider {}`** | **Ya (sejak v1.9)** — multi-region dinamis tanpa duplikasi blok | Tidak (harus tulis blok `provider` alias manual satu per satu) |
| **Flag `-exclude` di Plan/Apply** | **Ya (sejak v1.9)** — kecualikan 1 resource saat plan/apply | Tidak (hanya ada `-target`) |
| **Meta-Argument `enabled`** | **Ya (sejak v1.11)** — `enabled = var.create_nat` (lebih rapi dari `count = ? 1 : 0`) | Tidak (masih pakai `count = var.create_nat ? 1 : 0`) |
| **OCI Registry untuk Module/Provider** | **Ya (sejak v1.10)** — bisa push/pull via Docker/OCI registry (GHCR, ECR, Harbor) | Tidak |
| **Managed SaaS Resmi Vendor** | Tidak ada SaaS tunggal; didukung penuh oleh **Spacelift, env0, Scalr, Atlantis, GitLab** | **HCP Terraform** & **Terraform Enterprise** (plus Stacks & Actions) |
| **Ephemeral & Write-Only `_wo`** | Ya (sejak v1.11) | Ya (sejak v1.10 / v1.11) |
| **Native S3 State Locking** | Ya (`use_lockfile = true`, sejak v1.10) | Ya (`use_lockfile = true`, GA v1.11) |

---

## 3. Sejarah Versi & Update Fitur OpenTofu (1.6 s/d 1.13)

| Versi | Rilis | Fitur & Perubahan Penting |
| :--- | :--- | :--- |
| **1.6** | Jan 2024 | Rilis GA pertama sebagai *drop-in replacement* Terraform 1.6 dengan OpenTofu Registry resmi. |
| **1.7** | Apr 2024 | **Client-Side State & Plan Encryption** (`encryption {}` block: PBKDF2, AWS KMS, GCP KMS, OpenBao/Vault), blok `removed {}`, provider-defined functions. |
| **1.8** | Jul 2024 | **Early Variable & Local Evaluation** (pakai `var.*` & `local.*` di dalam `backend {}`, `module.source`, dan `encryption {}`), `.tofu` file extension support, provider mocking & overrides di `tofu test`. |
| **1.9** | Jan 2025 | **Provider Iteration (`for_each` pada `provider {}`)** dan flag **`-exclude`** pada `tofu plan` / `apply` / `destroy`. |
| **1.10** | Jun 2025 | **OCI Registry Support** untuk distribusi module/provider, **Native S3 State Locking (`use_lockfile = true`)**, `-target-file` & `-exclude-file`, OpenTelemetry tracing (eksperimental). |
| **1.11** | Des 2025 | **Ephemeral Resources & Write-Only Attributes** (secret tidak masuk state) dan meta-argument **`enabled = true/false`** pada resource & module. |
| **1.12** | Pert. 2026 | Dinamisasi `prevent_destroy` via ekspresi/variabel dan penyempurnaan *state-detachment*. |
| **1.13** | Akhir 2026 | Eksperimental built-in linting, dukungan library simbol lanjutan, dan binary resmi Windows ARM64. |

---

## 4. Fitur Unggulan OpenTofu & Contoh Implementasi

### 4.1. Client-Side State & Plan Encryption (Fitur Keamanan Paling Populer!)

Di Terraform biasa, isi `terraform.tfstate` dikirim dalam format plain-text JSON dan hanya bergantung pada enkripsi server storage (siapa pun yang punya akses baca bucket bisa membaca password di state). Di **OpenTofu**, state dan file `tfplan` **dienkripsi langsung di sisi klien** (AES-GCM) sebelum menyentuh disk atau S3/GCS!

#### Contoh A: Enkripsi dengan AWS KMS (Direkomendasikan untuk Produksi AWS)
```hcl
# encryption.tf
terraform {
  encryption {
    key_provider "aws_kms" "state_key" {
      kms_key_id = "arn:aws:kms:ap-southeast-1:123456789012:key/1234abcd-12ab-34cd-56ef-1234567890ab"
      region     = "ap-southeast-1"
      key_spec   = "AES_256"
    }

    method "aes_gcm" "state_method" {
      keys = key_provider.aws_kms.state_key
    }

    state {
      method   = method.aes_gcm.state_method
      enforced = true # Tolak membaca/menulis state yang tidak terenkripsi!
    }

    plan {
      method   = method.aes_gcm.state_method
      enforced = true # File binary tfplan juga ikut terenkripsi!
    }
  }
}
```

#### Contoh B: Enkripsi dengan Passphrase PBKDF2 (Cocok untuk On-Prem / MinIO / GitLab / Proxmox)
```hcl
variable "state_passphrase" {
  type      = string
  sensitive = true
}

terraform {
  encryption {
    key_provider "pbkdf2" "passphrase_key" {
      passphrase = var.state_passphrase # Kirim via env: export TF_VAR_state_passphrase="..."
    }

    method "aes_gcm" "enc_method" {
      keys = key_provider.pbkdf2.passphrase_key
    }

    state {
      method   = method.aes_gcm.enc_method
      enforced = true
    }
  }
}
```

*(OpenTofu juga mendukung `key_provider "gcp_kms"`, `key_provider "openbao"` / Vault, dan `fallback {}` untuk migrasi mulus dari state lama yang belum terenkripsi ke terenkripsi).*

---

### 4.2. Early Evaluation: Variabel di dalam `backend {}` & `module.source` (v1.8+)

Di Terraform klasik, memakai variabel di dalam blok `backend {}` akan error. Di **OpenTofu >= 1.8**, ini didukung penuh!

```hcl
variable "environment" {
  type = string
}

variable "module_version" {
  type    = string
  default = "v1.4.0"
}

terraform {
  backend "s3" {
    bucket       = "mycompany-tfstate-${var.environment}"
    key          = "app/${var.environment}/terraform.tfstate"
    region       = "ap-southeast-1"
    encrypt      = true
    use_lockfile = true
  }
}

module "vpc" {
  source = "git::https://github.com/myorg/tofu-modules.git//vpc?ref=${var.module_version}"
  # ...
}
```

---

### 4.3. Dynamic Multi-Region dengan `for_each` pada `provider {}` (v1.9+)

Tidak perlu lagi copy-paste blok `provider "aws" { alias = ... }` untuk setiap region!

```hcl
variable "target_regions" {
  type    = set(string)
  default = ["ap-southeast-1", "ap-northeast-1", "eu-west-1"]
}

provider "aws" {
  alias    = "by_region"
  for_each = var.target_regions
  region   = each.value
}

resource "aws_s3_bucket" "regional_logs" {
  for_each = var.target_regions
  provider = aws.by_region[each.value]
  bucket   = "mycompany-logs-${each.value}"
}
```

---

### 4.4. Flag `-exclude` (v1.9+) & Meta-Argument `enabled` (v1.11+)

```bash
# Terapkan semua perubahan KECUALI module database (misal sedang maintenance window)
tofu apply -exclude=module.database
```

```hcl
# Jauh lebih bersih dibanding `count = var.enable_nat ? 1 : 0` (v1.11+)
resource "aws_nat_gateway" "this" {
  lifecycle {
    enabled = var.enable_nat
  }

  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[0].id
}
```

---

## 5. Remote State & Kolaborasi Tim di OpenTofu

OpenTofu mendukung **seluruh backend remote state yang sama** dengan Terraform:
- **AWS S3** (`use_lockfile = true` native locking sejak OpenTofu 1.10, atau DynamoDB)
- **Google Cloud Storage (GCS)** (native locking)
- **Azure Blob Storage (`azurerm`)** (native blob lease locking)
- **OCI Object Storage / Huawei OBS / Cloudflare R2 / MinIO** (via `backend "s3"`)
- **GitLab-Managed Terraform State** (`backend "http"`)
- **PostgreSQL (`pg`)**, **Consul (`consul`)**, **Alibaba OSS (`oss`)**, **Tencent COS (`cos`)**

Keunggulan tambahannya: Anda bisa mengombinasikan **semua backend di atas** (termasuk GitLab HTTP, PostgreSQL, atau MinIO) dengan **OpenTofu Client-Side Encryption** agar bahkan administrator storage sekalipun tidak bisa membaca secret di dalam file state!

---

## 6. Cara Migrasi Aman dari Terraform ke OpenTofu

Migrasi dari Terraform (1.5–1.11) ke OpenTofu sangat mudah karena format konfigurasi & state kompatibel:

1. **Install OpenTofu**:
   ```bash
   # macOS
   brew install opentofu
   # Linux (official installer script)
   curl --proto '=https' --tlsv1.2 -fsSL https://get.opentofu.org/install-opentofu.sh -o install-opentofu.sh
   chmod +x install-opentofu.sh && ./install-opentofu.sh --install-method deb
   tofu version
   ```
2. **Backup State Anda (WAJIB!)**:
   ```bash
   terraform state pull > backup-before-tofu-$(date +%Y%m%d).tfstate
   ```
3. **Pastikan tidak ada perubahan tertunda di Terraform**:
   ```bash
   terraform plan   # Harus: "No changes."
   ```
4. **Inisialisasi dengan OpenTofu**:
   ```bash
   tofu init -upgrade
   ```
   *(OpenTofu akan mengunduh provider dari `registry.opentofu.org` dan memperbarui `.terraform.lock.hcl`)*
5. **Verifikasi dengan Plan**:
   ```bash
   tofu plan        # Harus tetap: "No changes. Your infrastructure matches the configuration."
   ```
6. **Commit `.terraform.lock.hcl` & ganti perintah `terraform` menjadi `tofu`** di CI/CD (GitHub Actions / GitLab CI / Jenkins).

> **Catatan Kompatibilitas**: Jika Anda mulai memakai fitur **khusus OpenTofu** (seperti `encryption {}`, `provider for_each`, atau `enabled`), proyek tersebut tidak bisa lagi dijalankan mundur menggunakan binary `terraform`. Pastikan seluruh tim & CI sudah sepakat menggunakan `tofu`.

---

## 7. Use Case CI/CD (GitHub Actions, GitLab CI, Jenkins) & Security VA

### 7.1. Contoh GitHub Actions (dengan `opentofu/setup-opentofu`)

```yaml
name: OpenTofu CI/CD

on:
  pull_request:
    branches: [main]
  push:
    branches: [main]

permissions:
  id-token: write
  contents: read

concurrency:
  group: opentofu-prod
  cancel-in-progress: false

jobs:
  tofu:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Configure AWS OIDC
        uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: arn:aws:iam::123456789012:role/github-tofu-deployer
          aws-region: ap-southeast-1

      - name: Setup OpenTofu
        uses: opentofu/setup-opentofu@v1
        with:
          tofu_version: 1.11.0

      - name: Format, Init & Validate
        run: |
          tofu fmt -check -recursive
          tofu init
          tofu validate

      - name: Security VA Scan (Trivy)
        uses: aquasecurity/trivy-action@0.28.0
        with:
          scan-type: config
          scan-ref: .
          severity: HIGH,CRITICAL
          exit-code: "1"

      - name: Plan
        run: tofu plan -out=tfplan

      - name: Apply (hanya di main)
        if: github.ref == 'refs/heads/main' && github.event_name == 'push'
        run: tofu apply -auto-approve tfplan
```

### 7.2. GitLab CI & Jenkins
- **GitLab CI**: Ganti image container menjadi **`ghcr.io/opentofu/opentofu:1.11`** (atau image OpenTofu resmi) dan ganti `terraform` menjadi `tofu`. GitLab-Managed Terraform State (`backend "http"`) bekerja 100% identik dengan OpenTofu!
- **Jenkins**: Gunakan docker agent `ghcr.io/opentofu/opentofu:1.11` dengan `disableConcurrentBuilds()`.
- **Security Scanning (VA)**: Seluruh tool open-source (**Trivy, Checkov, TFLint, OPA/Conftest, Gitleaks**) mendukung kode OpenTofu (`*.tf` / `*.tofu` & `tofu show -json tfplan`).

---

## 8. Cheatsheet Cepat CLI `tofu`

Hampir semua perintah `tofu` identik 1:1 dengan `terraform`, ditambah beberapa flag eksklusif OpenTofu:

```bash
# --- Siklus Dasar ---
tofu init                                  # Init provider, module & backend
tofu init -upgrade                         # Upgrade provider & module
tofu init -migrate-state                   # Migrasi state ke backend baru
tofu fmt -recursive                        # Format kode HCL
tofu validate                              # Validasi konfigurasi
tofu plan -out=tfplan                      # Dry-run & simpan plan
tofu apply tfplan                          # Terapkan perubahan
tofu destroy                               # Hapus seluruh resource

# --- Fitur Eksklusif & Lanjutan OpenTofu ---
tofu plan -exclude=module.database         # Kecualikan target tertentu (OpenTofu >= 1.9)
tofu apply -exclude-file=excludes.txt      # Daftar pengecualian dari file (OpenTofu >= 1.10)
tofu apply -replace="aws_instance.web"     # Recreate 1 resource spesifik
tofu plan -refresh-only                    # Cek drift cloud vs state
tofu test -verbose                         # Jalankan unit/integration test (*.tftest.hcl)

# --- State Management ---
tofu state list                            # Daftar resource di state
tofu state show <addr>                     # Detail atribut resource di state
tofu state mv <src> <dst>                  # Pindah alamat di state
tofu state rm <addr>                       # Hapus dari state (aman di cloud)
tofu state pull > backup.tfstate           # Unduh state (otomatis terdekripsi di stdout jika encrypted)
tofu force-unlock <LOCK_ID>                # Lepas lock yang nyangkut

# --- Inspeksi & Cross-Platform Lock ---
tofu output -raw <nama>                    # Ambil nilai output mentah
tofu show -json tfplan | jq .              # Inspeksi plan JSON
tofu console                               # REPL uji ekspresi HCL
tofu providers lock -platform=linux_amd64 -platform=darwin_arm64
```

> **Environment Variables**: OpenTofu tetap membaca `TF_VAR_*`, `TF_LOG`, `TF_LOG_PATH`, `TF_IN_AUTOMATION`, dan `TF_CLI_ARGS` agar kompatibel dengan script lama, sekaligus mendukung prefix `OPENTOFU_*` / `TOFU_*` pada konfigurasi tertentu.

---

## 9. Troubleshooting Masalah Umum OpenTofu

| Masalah | Penyebab | Solusi |
| :--- | :--- | :--- |
| **`Error: state data is not encrypted`** saat mengaktifkan `encryption {}` pada proyek lama | State lama masih plain-text, sedangkan `enforced = true` langsung diaktifkan. | Tambahkan blok `fallback { method = method.unencrypted.migrate }` sementara, jalankan `tofu apply` / refresh agar state ditulis ulang terenkripsi, lalu hapus `fallback` dan set `enforced = true`. |
| **`Error: Failed to decrypt state`** | Passphrase salah, IAM Role tidak punya izin `kms:Decrypt`, atau `key_provider` berubah. | Pastikan env `TF_VAR_state_passphrase` benar atau role CI memiliki izin `kms:Decrypt` + `kms:Encrypt` pada KMS Key terkait. |
| **Provider checksum mismatch setelah migrasi dari Terraform** | `.terraform.lock.hcl` sebelumnya mengarah ke hash yang sedikit berbeda atau OS berbeda. | Jalankan `tofu providers lock -platform=linux_amd64 -platform=darwin_arm64` lalu commit `.terraform.lock.hcl`. |
| **`Error acquiring the state lock`** | Proses CI/developer lain masih berjalan atau crash di tengah jalan. | Verifikasi Lock Info (`Who` & `Created`). Jika dipastikan orphan, jalankan `tofu force-unlock <LOCK_ID>`. |
| **Error sintaks `.tofu` tidak terbaca oleh tool eksternal** | Beberapa linter lama hanya mencari ekstensi `*.tf`. | Tetap gunakan ekstensi standar `*.tf` (kecuali memang perlu menimpa file khusus OpenTofu dengan `.tofu`). |
