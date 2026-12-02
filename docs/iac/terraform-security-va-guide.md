# Panduan Keamanan Terraform (DevSecOps IaC): VA Check, Tool Open-Source & Snyk, Konfigurasi, dan Use Case CI/CD

Panduan praktis mengamankan proyek **Terraform** secara menyeluruh (*Shift-Left Security*) — mulai dari pemindaian kerentanan/miskonfigurasi (*Vulnerability Assessment / IaC Security Scanning*), deteksi secret, *Policy-as-Code*, perbandingan tool **Open-Source** (Trivy, Checkov, TFLint, OPA/Conftest, Gitleaks, KICS) vs **Snyk IaC**, lengkap dengan file konfigurasi siap pakai dan integrasi **Pre-Commit, GitHub Actions, serta GitLab CI**.

---

## Daftar Isi

1. [Risiko Keamanan Utama pada Terraform](#1-risiko-keamanan-utama-pada-terraform)
2. [Perbandingan Tool VA & Security Check untuk Terraform (Open-Source vs Snyk)](#2-perbandingan-tool-va--security-check-untuk-terraform-open-source-vs-snyk)
3. [Konfigurasi & Penggunaan Tool Security (Open-Source & Snyk)](#3-konfigurasi--penggunaan-tool-security-open-source--snyk)
4. [Use Case 1: Shift-Left di Laptop Developer (`pre-commit`)](#4-use-case-1-shift-left-di-laptop-developer-pre-commit)
5. [Use Case 2: Security Gate di CI/CD (GitHub Actions & GitLab CI)](#5-use-case-2-security-gate-di-cicd-github-actions--gitlab-ci)
6. [Use Case 3: Scan pada `tfplan.json` (Akurasi Tinggi Sebelum Apply)](#6-use-case-3-scan-pada-tfplanjson-akurasi-tinggi-sebelum-apply)
7. [Checklist Hardening Terraform & State di Produksi](#7-checklist-hardening-terraform--state-di-produksi)

---

## 1. Risiko Keamanan Utama pada Terraform

Sebelum memilih tool, pahami 4 kategori celah keamanan yang paling sering muncul di repositori Terraform:

1. **Cloud Misconfiguration (IaC VA)**:
   - Bucket S3 / GCS / Blob Storage terbuka ke publik.
   - Security Group / Firewall membuka port `22` (SSH), `3389` (RDP), atau `3306/5432` (DB) ke `0.0.0.0/0`.
   - Storage / EBS / RDS / Disk tidak dienkripsi (*unencrypted at-rest*).
   - EC2 masih mengizinkan **IMDSv1** (rentan SSRF credential theft) atau VM memiliki Public IP padahal seharusnya private.
   - IAM Policy terlalu longgar (`Action: "*"`, `Resource: "*"` / *over-privileged*).
2. **Secret & Credential Leaks**:
   - Password database, API token, atau AWS Access Key di-hardcode di `.tf` atau tidak sengaja di-commit di `terraform.tfvars`.
   - File `terraform.tfstate` atau binary `tfplan` ter-commit ke Git (menyimpan secret dalam plain-text!).
3. **Supply Chain & Integrity Risk**:
   - Module Git memakai `?ref=main` tanpa versi/commit SHA sehingga perubahan berbahaya di upstream langsung masuk saat `init`.
   - `.terraform.lock.hcl` tidak di-commit atau checksum provider tidak diverifikasi.
4. **Pelanggaran Kepatuhan Internal (*Compliance / Governance*)**:
   - Resource dibuat di luar region yang diizinkan regulasi (misal luar Indonesia/Singapura).
   - Resource tidak memiliki mandatory tags (`Owner`, `CostCenter`, `Environment`).

---

## 2. Perbandingan Tool VA & Security Check untuk Terraform (Open-Source vs Snyk)

> **Catatan Penting**: Tool populer lama **`tfsec`** kini telah **resmi digabungkan (merged) ke dalam `Trivy`** oleh Aqua Security. Untuk proyek baru, gunakan **Trivy** secara langsung.

| Tool | Lisensi / Biaya | Fokus Utama | Scan `.tf` & `tfplan.json`? | Kelebihan Utama |
| :--- | :--- | :--- | :--- | :--- |
| **Trivy** *(Aqua Security)* | **Open-Source** (Apache 2.0) | IaC Misconfiguration + Secret Scan + Container/Dep VA | Ya (`.tf` & `tfplan.json`) | **All-in-one**, sangat cepat (Go binary), pengganti resmi `tfsec`, output SARIF native untuk GitHub Security, bisa tulis custom check Rego. |
| **Checkov** *(Bridgecrew/Prisma)* | **Open-Source** (Apache 2.0) | IaC Misconfiguration + Compliance (CIS, PCI-DSS, HIPAA, SOC2) | Ya (`.tf` & `tfplan.json`) | **1.000+ aturan bawaan** sangat lengkap untuk AWS/GCP/Azure/OCI/K8s, *graph-based check* (melihat relasi antar resource!), custom policy YAML/Python mudah ditulis. |
| **TFLint** | **Open-Source** (MPL 2.0) | Linting & Semantic Validation Terraform | `.tf` | Menangkap error spesifik provider (tipe instance salah, deprecated argument, standar penamaan) sebelum `plan`. |
| **OPA / Conftest** *(CNCF)* | **Open-Source** (Apache 2.0) | Custom Policy-as-Code (Rego) | Ya (terutama `tfplan.json`) | Standar emas untuk aturan bisnis/regulasi internal perusahaan yang tidak ada di scanner umum. |
| **Gitleaks** / **TruffleHog** | **Open-Source** (MIT / AGPL) | Secret & Credential Scanning | Semua file + riwayat Git | Spesialis mendeteksi API key, token, private key di kode & commit history sebelum di-push. |
| **KICS** *(Checkmarx)* | **Open-Source** (Apache 2.0) | IaC Misconfiguration Scanner | `.tf` | Ribuan query berbasis Rego, mendukung banyak format IaC (Terraform, Ansible, CloudFormation, K8s). |
| **Snyk IaC** | **Freemium / Komersial** | IaC VA + Cloud Context + Drift + AppSec Dashboard | Ya (`.tf` & `tfplan.json`) | Dashboard enterprise rapi, pemetaan compliance, integrasi IDE/PR mulus, fitur `snyk iac describe` (drift). Gratis untuk limit terbatas; berbayar untuk tim/enterprise. |

### Rekomendasi Kombinasi *Open-Source Stack* Terbaik (100% Gratis & Production-Grade)

Untuk mayoritas tim, kombinasi 4 tool open-source berikut sudah mencakup 95%+ kebutuhan DevSecOps IaC tanpa biaya lisensi:
1. **Gitleaks** → cegah kebocoran secret/password di Git.
2. **TFLint** → cegah kesalahan sintaks/semantik provider & jaga standar kode.
3. **Trivy** *(atau **Checkov**)* → deteksi otomatis cloud misconfiguration / VA.
4. **OPA / Conftest** → tegakkan aturan khusus perusahaan (region, mandatory tags, whitelist instance type) pada `tfplan.json`.

---

## 3. Konfigurasi & Penggunaan Tool Security (Open-Source & Snyk)

---

### 3.1. Trivy (Open-Source — Misconfiguration & Secret Scanner)

**Instalasi cepat (Linux/macOS):**
```bash
# macOS
brew install trivy

# Linux (Debian/Ubuntu) / atau pakai Docker: docker run --rm -v $(pwd):/src aquasec/trivy config /src
curl -sfL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh | sudo sh -s -- -b /usr/local/bin
```

**Menjalankan Scan:**
```bash
# Scan misconfiguration & secret di seluruh folder Terraform
trivy fs --scanners misconfig,secret --severity HIGH,CRITICAL --exit-code 1 .

# Scan spesifik hanya IaC config dengan variabel dari prod.tfvars
trivy config --tf-vars env/prod.tfvars --severity HIGH,CRITICAL --exit-code 1 .

# Output format SARIF (untuk GitHub Code Scanning / Security Tab)
trivy config --format sarif --output trivy-results.sarif .
```

**File Konfigurasi `trivy.yaml` (taruh di root repository):**
```yaml
# trivy.yaml
severity:
  - HIGH
  - CRITICAL

exit-code: 1

scan:
  scanners:
    - misconfig
    - secret
  skip-dirs:
    - "**/.terraform"
    - "**/tests"

misconfiguration:
  terraform:
    exclude-downloaded-modules: false # Ikut audit module yang diunduh!
```

**Mengelola Pengecualian (*Exception*) yang Aman & Teraudit (`.trivyignore.yaml`):**
```yaml
# .trivyignore.yaml — SELALU sertakan `expired_at` & `statement` alasan bisnis!
misconfigurations:
  - id: AVD-AWS-0104
    paths:
      - "infra/prod/modules/network/main.tf"
    expired_at: 2027-06-01
    statement: "Egress 0.0.0.0/0 port 443 dibutuhkan untuk AWS SSM & OS security updates (Approved by SecOps Ticket #SEC-412)."
```
*(Atau inline di atas resource HCL: `# trivy:ignore:AVD-AWS-0104`)*

---

### 3.2. Checkov (Open-Source — 1.000+ Compliance & Graph Checks)

**Instalasi:**
```bash
pip install checkov
# Atau via Docker (tanpa perlu install Python lokal):
# docker run --rm -v $(pwd):/tf bridgecrew/checkov -d /tf
```

**Menjalankan Scan:**
```bash
# Scan folder Terraform
checkov -d . --framework terraform

# Scan dengan fail hanya pada severity HIGH & CRITICAL (butuh API key gratis atau gunakan daftar check)
checkov -d . --framework terraform --compact --quiet

# Scan terhadap hasil `terraform plan` JSON (lebih akurat karena semua variable & module sudah ter-resolve!)
terraform plan -out=tfplan
terraform show -json tfplan > tfplan.json
checkov -f tfplan.json --framework terraform_plan
```

**File Konfigurasi `.checkov.yaml` (taruh di root repository):**
```yaml
# .checkov.yaml
framework:
  - terraform
  - secrets

directory:
  - ./infra

skip-path:
  - ".terraform"
  - "examples"

# Contoh skip check tertentu secara global jika memang tidak relevan
skip-check:
  - CKV_AWS_144 # S3 cross-region replication tidak wajib di dev

compact: true
quiet: true
soft-fail: false # Return exit code 1 (gagalkan CI) jika ada temuan!
```

**Contoh Custom Policy Checkov (YAML — `custom_policies/require_owner_tag.yaml`):**
```yaml
metadata:
  id: "CKV2_CUSTOM_1"
  name: "Pastikan semua S3 bucket memiliki tag Owner dan Environment"
  category: "GENERAL_SECURITY"
definition:
  and:
    - cond_type: "attribute"
      resource_types:
        - "aws_s3_bucket"
      attribute: "tags.Owner"
      operator: "exists"
    - cond_type: "attribute"
      resource_types:
        - "aws_s3_bucket"
      attribute: "tags.Environment"
      operator: "exists"
```
Jalankan dengan: `checkov -d . --external-checks-dir ./custom_policies`

**Inline Exception di HCL (dengan alasan wajib):**
```hcl
resource "aws_s3_bucket" "public_static_web" {
  # checkov:skip=CKV_AWS_18:Access logging ditangani oleh CloudFront distribution
  bucket = "mycompany-public-static-site"
}
```

---

### 3.3. TFLint (Open-Source — Terraform Semantic Linter)

**File Konfigurasi `.tflint.hcl`:**
```hcl
# .tflint.hcl
config {
  call_module_type = "local"
  force            = false
}

# Plugin standar Terraform (naming, unused declarations, version pinning)
plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

# Aktifkan plugin sesuai cloud yang dipakai (AWS / Google / AzureRM)
plugin "aws" {
  enabled = true
  version = "0.35.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}

# Contoh aturan tambahan: wajibkan semua variable punya description & type
rule "terraform_documented_variables" {
  enabled = true
}

rule "terraform_typed_variables" {
  enabled = true
}

rule "terraform_pinned_version" {
  enabled = true
}
```

**Cara Menjalankan:**
```bash
tflint --init          # Unduh plugin yang didefinisikan di .tflint.hcl
tflint --recursive     # Lint seluruh folder & child modules
```

---

### 3.4. OPA / Conftest (Open-Source — Custom Policy-as-Code dengan Rego)

Sangat efektif untuk menegakkan **aturan khusus organisasi** (seperti pembatasan region, larangan destroy database di prod, atau wajib tag tertentu) terhadap file `tfplan.json`.

**Contoh Policy `policy/terraform.rego`:**
```rego
package main

import rego.v1

# 1. Blokir Security Group yang membuka SSH (22) atau RDP (3389) ke 0.0.0.0/0
deny contains msg if {
  some rc in input.resource_changes
  rc.type == "aws_vpc_security_group_ingress_rule"
  rc.change.after.cidr_ipv4 == "0.0.0.0/0"
  rc.change.after.from_port in {22, 3389}
  msg := sprintf("SECURITY VIOLATION: %s membuka port sensitif (%d) ke publik 0.0.0.0/0!", [rc.address, rc.change.after.from_port])
}

# 2. Wajibkan semua resource yang dibuat memiliki tag Environment & Owner
required_tags := {"Environment", "Owner"}

deny contains msg if {
  some rc in input.resource_changes
  "create" in rc.change.actions
  tags := object.get(rc.change.after, "tags_all", object.get(rc.change.after, "tags", {}))
  missing := required_tags - {k | tags[k]}
  count(missing) > 0
  msg := sprintf("COMPLIANCE VIOLATION: %s tidak memiliki tag wajib: %v", [rc.address, missing])
}

# 3. Cegah penghapusan (destroy) database RDS secara tidak sengaja lewat PR biasa
deny contains msg if {
  some rc in input.resource_changes
  rc.type == "aws_db_instance"
  "delete" in rc.change.actions
  msg := sprintf("CHANGE GUARDRAIL: Penghapusan RDS %s diblokir otomatis! Butuh bypass approval khusus.", [rc.address])
}
```

**Cara Menjalankan:**
```bash
terraform plan -out=tfplan
terraform show -json tfplan > tfplan.json
conftest test tfplan.json -p ./policy
```

---

### 3.5. Gitleaks (Open-Source — Secret Scanner)

**File Konfigurasi `.gitleaks.toml`:**
```toml
title = "Terraform Repo Secret Policy"

[extend]
useDefault = true

[allowlist]
description = "Abaikan file contoh placeholder"
paths = [
  '''terraform\.tfvars\.example$''',
]
```

**Cara Menjalankan:**
```bash
gitleaks detect --source . --verbose            # Scan seluruh git history
gitleaks protect --staged --verbose             # Scan hanya file yang akan di-commit (pre-commit)
```

---

### 3.6. Snyk IaC (Freemium / Enterprise Alternative)

Jika organisasi sudah menggunakan ekosistem **Snyk** (AppSec + Container + IaC dalam 1 dashboard):

**Instalasi & Autentikasi:**
```bash
npm install -g snyk   # atau: brew tap snyk/tap && brew install snyk
snyk auth             # Login browser (atau set env SNYK_TOKEN di CI/CD)
```

**Menjalankan Snyk IaC Scan:**
```bash
# Scan seluruh file .tf di repo, gagalkan build jika ada temuan HIGH/CRITICAL
snyk iac test --severity-threshold=high .

# Scan dengan file tfvars spesifik
snyk iac test --var-file=env/prod.tfvars --severity-threshold=high .

# Scan tfplan.json & kirim hasil ke Dashboard Snyk Web
terraform show -json tfplan > tfplan.json
snyk iac test tfplan.json --report

# Output SARIF untuk GitHub Security Tab
snyk iac test --sarif-file-output=snyk-iac.sarif .
```

**File Konfigurasi `.snyk` (Ignore/Exception dengan Expiry Date):**
```yaml
# .snyk
version: v1.25.0
ignore:
  SNYK-CC-TF-1:
    - 'infra/prod/modules/network/main.tf > resource > aws_security_group[web]':
        reason: 'Public ALB memang harus menerima HTTPS 443 dari 0.0.0.0/0'
        expires: 2027-06-01T00:00:00.000Z
```

---

## 4. Use Case 1: Shift-Left di Laptop Developer (`pre-commit`)

Menangkap celah keamanan **sebelum kode masuk Git** jauh lebih murah dan cepat dibanding menangkapnya setelah `apply` ke produksi. Gunakan framework [`pre-commit`](https://pre-commit.com/) + `pre-commit-terraform`.

**1. Buat file `.pre-commit-config.yaml` di root repository:**
```yaml
repos:
  # 1. Cegah kebocoran secret/API key sebelum commit
  - repo: https://github.com/gitleaks/gitleaks
    rev: v8.21.2
    hooks:
      - id: gitleaks

  # 2. Rangkaian validasi, linting, dan VA scanning Terraform
  - repo: https://github.com/antonbabenko/pre-commit-terraform
    rev: v1.96.2
    hooks:
      - id: terraform_fmt
      - id: terraform_validate
      - id: terraform_tflint
        args:
          - --args=--config=__GIT_WORKING_DIR__/.tflint.hcl
      - id: terraform_trivy
        args:
          - --args=--severity=HIGH,CRITICAL
      - id: terraform_checkov
        args:
          - --args=--config-file=__GIT_WORKING_DIR__/.checkov.yaml
```

**2. Aktivasi sekali oleh setiap developer:**
```bash
pip install pre-commit
pre-commit install
# Uji manual ke seluruh file saat ini:
pre-commit run --all-files
```
Sekarang setiap kali developer mengetik `git commit`, sistem otomatis memeriksa format, secret, TFLint, Trivy, dan Checkov terlebih dahulu!

---

## 5. Use Case 2: Security Gate di CI/CD (GitHub Actions & GitLab CI)

Pre-commit di laptop bisa dilewati dengan `--no-verify`, sehingga **Security Gate wajib ditegakkan di CI/CD** (melalui *Branch Protection Rules* / *Required Status Checks*).

### 5.1. GitHub Actions (Open-Source Full Security Gate + SARIF Upload)

Simpan di `.github/workflows/terraform-security.yml`:

```yaml
name: Terraform Security & VA Gate

on:
  pull_request:
    branches: [main]
    paths: ["infra/**", "samples/**"]

permissions:
  contents: read
  security-events: write # Wajib agar Trivy/Checkov bisa upload SARIF ke tab GitHub Security!

jobs:
  security-scan:
    name: Secret, Lint & IaC VA Scan
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0 # Dibutuhkan Gitleaks untuk cek riwayat commit PR

      # 1. Secret Scanning (Gitleaks)
      - name: Run Gitleaks Secret Scan
        uses: gitleaks/gitleaks-action@v2
        env:
          GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}

      # 2. Terraform Format Check
      - uses: hashicorp/setup-terraform@v3
        with:
          terraform_version: 1.11.0

      - name: Terraform Format Check
        run: terraform fmt -check -recursive

      # 3. TFLint Semantic Linting
      - name: Setup TFLint
        uses: terraform-linters/setup-tflint@v4

      - name: Run TFLint
        run: |
          tflint --init
          tflint --recursive

      # 4. Trivy IaC VA Scan -> Upload SARIF ke GitHub Security Tab
      - name: Run Trivy IaC Misconfiguration Scan
        uses: aquasecurity/trivy-action@0.28.0
        with:
          scan-type: config
          scan-ref: .
          format: sarif
          output: trivy-iac.sarif
          severity: HIGH,CRITICAL
          exit-code: "1"

      - name: Upload Trivy SARIF to GitHub Security
        if: always()
        uses: github/codeql-action/upload-sarif@v3
        with:
          sarif_file: trivy-iac.sarif

      # 5. Checkov Compliance Scan (CIS / SOC2 / Custom Policies)
      - name: Run Checkov IaC Scan
        uses: bridgecrewio/checkov-action@v12
        with:
          directory: .
          framework: terraform
          soft_fail: false # Blokir PR jika ada pelanggaran
```

### 5.2. GitLab CI (Security Stage Sebelum `plan` & `apply`)

Tambahkan stage `security` ke `.gitlab-ci.yml`:

```yaml
stages:
  - security
  - plan
  - apply

gitleaks_scan:
  stage: security
  image:
    name: zricethezav/gitleaks:latest
    entrypoint: [""]
  script:
    - gitleaks detect --source . --verbose --redact

trivy_iac_scan:
  stage: security
  image:
    name: aquasec/trivy:latest
    entrypoint: [""]
  script:
    - trivy config --severity HIGH,CRITICAL --exit-code 1 .

checkov_scan:
  stage: security
  image:
    name: bridgecrew/checkov:latest
    entrypoint: [""]
  script:
    - checkov -d . --framework terraform --compact --quiet
```

---

## 6. Use Case 3: Scan pada `tfplan.json` (Akurasi Tinggi Sebelum Apply)

**Mengapa scan file `.tf` mentah saja kadang kurang akurat?**
Karena saat membaca `.tf` statis, scanner sering tidak tahu nilai akhir dari variabel `var.*`, `locals`, ekspresi kondisional (`var.env == "prod" ? ...`), atau output dari `data` source & remote module.

**Solusi terbaik (Best Practice Produksi)**: jalankan scanner **setelah `terraform plan`** pada file JSON hasil plan:

```bash
# 1. Buat binary plan dan konversi ke JSON
terraform plan -out=tfplan
terraform show -json tfplan > tfplan.json

# 2. Audit hasil plan final dengan Trivy, Checkov, dan OPA/Conftest
trivy config --severity HIGH,CRITICAL --exit-code 1 tfplan.json
checkov -f tfplan.json --framework terraform_plan
conftest test tfplan.json -p ./policy

# 3. Hapus tfplan.json segera setelah scan (bisa mengandung nilai sensitif!)
rm -f tfplan.json

# 4. Hanya jika semua security gate LULUS -> lanjutkan apply!
terraform apply tfplan
```

---

## 7. Checklist Hardening Terraform & State di Produksi

Gunakan checklist ini untuk melengkapi tool VA scanner:

- [ ] **Nol Secret di Git & State**:
  - Jangan pernah commit `*.tfstate`, `*.tfplan`, atau `*.tfvars` berisi rahasia.
  - Di Terraform **1.10+ / 1.11+**, gunakan **`ephemeral = true`** dan **Write-Only Arguments (`_wo`)** agar password database/API key tidak pernah tertulis ke state.
  - Simpan rahasia di Secret Manager (AWS Secrets Manager, GCP Secret Manager, Azure Key Vault, atau HashiCorp Vault).
- [ ] **Remote State Terenkripsi & Terisolasi**:
  - Aktifkan **Encryption at Rest (KMS/AES-256)**, **TLS in Transit**, **Block Public Access**, dan **Object Versioning** pada bucket state.
  - Pisahkan state antar environment (`dev` vs `prod`) dan antar layer (`network`, `iam`, `compute`).
- [ ] **CI/CD Keyless Auth (OIDC / Workload Identity)**:
  - Hilangkan static `AWS_SECRET_ACCESS_KEY` / GCP JSON Key di GitHub/GitLab Secrets — ganti dengan **OIDC / Workload Identity Federation** dengan token berumur singkat (short-lived).
- [ ] **Supply Chain Pinning**:
  - Selalu commit `.terraform.lock.hcl` ke Git.
  - Pin versi eksak atau pessimistic constraint pada provider (`~> 5.80`) dan semua remote module (`version = "5.16.0"` atau `?ref=<tag/commit-sha>`).
- [ ] **Governance & Review**:
  - Aktifkan **CODEOWNERS** (tim Security wajib approve PR yang menyentuh `modules/iam`, `modules/rbac`, `.trivyignore.yaml`, `.checkov.yaml`, atau `policy/`).
  - Setiap pengecualian (`ignore`/`skip`) di scanner **wajib menyertakan alasan bisnis + tanggal kedaluwarsa (`expired_at`)** agar ditinjau ulang secara berkala.
- [ ] **Deteksi Drift Berkala**:
  - Jadwalkan cron CI harian/mingguan menjalankan `terraform plan -refresh-only -detailed-exitcode` dan kirim notifikasi ke Slack/Teams jika exit code = `2` (ada perubahan manual di luar Terraform).
