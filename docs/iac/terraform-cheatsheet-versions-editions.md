# Terraform Cheatsheet Command, Sejarah Versi & Update Produk, serta Perbandingan Edisi (Community vs HCP vs Enterprise)

Dokumen ringkas namun lengkap sebagai referensi harian untuk **perintah CLI Terraform**, **linimasa update versi & produk HashiCorp Terraform**, serta **perbedaan lengkap antara versi Free/Community Edition, HCP Terraform (SaaS), dan Terraform Enterprise (Self-Hosted)**.

---

## Daftar Isi

1. [Terraform CLI Cheatsheet & Cara Penggunaannya](#1-terraform-cli-cheatsheet--cara-penggunaannya)
2. [Resep Cepat Skenario Operasional Harian](#2-resep-cepat-skenario-operasional-harian)
3. [Sejarah Versi Terraform & Update Produk (0.12 s/d 1.16)](#3-sejarah-versi-terraform--update-produk-012-sd-116)
4. [Perbedaan Edisi: Community Edition vs HCP Terraform vs Terraform Enterprise](#4-perbedaan-edisi-community-edition-vs-hcp-terraform-vs-terraform-enterprise)
5. [Panduan Memilih Edisi yang Tepat](#5-panduan-memilih-edisi-yang-tepat)

---

## 1. Terraform CLI Cheatsheet & Cara Penggunaannya

### 1.1. Core Workflow (`init`, `fmt`, `validate`, `plan`, `apply`, `destroy`)

| Perintah | Fungsi & Kapan Dipakai | Contoh Penggunaan |
| :--- | :--- | :--- |
| `terraform init` | Inisialisasi folder kerja, unduh provider & module, hubungkan backend state. | `terraform init` |
| `terraform init -upgrade` | Upgrade provider & module ke versi terbaru yang masih cocok dengan constraint di `versions.tf`. | `terraform init -upgrade` |
| `terraform init -migrate-state` | Pindah ke backend baru dan salin state lama ke backend tujuan. | `terraform init -migrate-state` |
| `terraform init -reconfigure` | Ganti konfigurasi backend secara bersih tanpa memindahkan state lokal. | `terraform init -reconfigure -backend-config=env/prod.tfbackend` |
| `terraform init -backend=false` | Unduh provider/module tanpa koneksi backend (berguna di CI lint/validate). | `terraform init -backend=false` |
| `terraform fmt` | Merapikan indentasi & format HCL sesuai standar kanonik. | `terraform fmt -recursive` |
| `terraform fmt -check` | Cek kerapian format tanpa mengubah file (exit code != 0 jika belum rapi; wajib di CI). | `terraform fmt -check -recursive -diff` |
| `terraform validate` | Validasi sintaks HCL, tipe variabel, dan referensi internal (offline, tidak ke cloud API). | `terraform validate` |
| `terraform plan` | Simulasi (*dry-run*) perubahan: `+ create`, `~ update`, `- destroy`, `-/+ replace`. | `terraform plan -var-file=env/prod.tfvars` |
| `terraform plan -out=<file>` | Menyimpan rencana eksekusi ke binary file agar `apply` 100% identik dengan `plan`. | `terraform plan -out=tfplan` |
| `terraform plan -detailed-exitcode` | Exit code `0` (no change), `1` (error), `2` (ada perubahan) — berguna untuk otomasi/drift check. | `terraform plan -detailed-exitcode` |
| `terraform apply` | Eksekusi perubahan infrastruktur ke Cloud API dan memperbarui file State. | `terraform apply tfplan` |
| `terraform apply -auto-approve` | Apply tanpa prompt konfirmasi interaktif (hanya untuk CI/CD terkontrol). | `terraform apply -auto-approve` |
| `terraform apply -replace=<addr>` | Paksa recreate (destroy & create) 1 resource spesifik (pengganti `terraform taint`). | `terraform apply -replace='aws_instance.web["api"]'` |
| `terraform destroy` | Hapus seluruh resource yang tercatat di state saat ini. | `terraform destroy` |
| `terraform destroy -target=<addr>` | Hapus 1 resource/module spesifik saja (gunakan hati-hati). | `terraform destroy -target=aws_instance.temp` |

> **Flag Global Berguna untuk `plan` / `apply`**:
> - `-var="key=value"` : Override satu input variable dari CLI.
> - `-var-file="prod.tfvars"` : Muat nilai variabel dari file tertentu.
> - `-target=module.vpc` : Batasi eksekusi hanya ke 1 target (hanya untuk darurat/bootstrap, bukan kebiasaan rutin).
> - `-parallelism=20` : Ubah jumlah operasi API paralel (default `10`).
> - `-lock=false` : Matikan state locking (berbahaya, jangan dipakai untuk operasi tulis di tim!).
> - `-no-color` : Hilangkan warna ANSI (bersih untuk log CI/CD).

---

### 1.2. State Management & Recovery (`terraform state` & `force-unlock`)

> **Tips Aman**: Selalu backup sebelum memodifikasi state manual: `terraform state pull > backup-$(date +%Y%m%d-%H%M%S).tfstate`

| Perintah | Fungsi | Contoh Penggunaan |
| :--- | :--- | :--- |
| `terraform state list` | Mendaftar seluruh alamat resource yang tercatat di state. | `terraform state list` / `terraform state list module.network` |
| `terraform state show <addr>` | Melihat seluruh atribut satu resource di dalam state. | `terraform state show aws_vpc.main` (atau `-json` di TF >= 1.16) |
| `terraform state mv <src> <dst>` | Memindahkan/rename alamat resource di state tanpa destroy-recreate (alternatif deklaratif: blok `moved {}`). | `terraform state mv aws_instance.web module.compute.aws_instance.web` |
| `terraform state rm <addr>` | Menghapus resource dari state **TANPA menghapus resource di cloud** (alternatif deklaratif: blok `removed {}`). | `terraform state rm aws_s3_bucket.shared_logs` |
| `terraform state pull` | Mengunduh isi remote state terbaru ke stdout dalam format JSON. | `terraform state pull > current.tfstate` |
| `terraform state push <file>` | Menimpa remote state dengan file lokal (**sangat berisiko**, khusus disaster recovery). | `terraform state push recovered.tfstate` |
| `terraform state replace-provider` | Mengganti sumber registry provider yang tercatat di state. | `terraform state replace-provider registry.terraform.io/-/aws hashicorp/aws` |
| `terraform force-unlock <ID>` | Melepas paksa state lock yang nyangkut akibat proses mati mendadak (**pastikan tidak ada proses lain berjalan!**). | `terraform force-unlock 9f8e7d6c-1234-5678-90ab-cdef12345678` |

---

### 1.3. Drift Detection, Import, & Refactoring

| Perintah | Fungsi | Contoh Penggunaan |
| :--- | :--- | :--- |
| `terraform plan -refresh-only` | Mendeteksi *drift* (perubahan manual di cloud console) tanpa merencanakan perubahan ke cloud. | `terraform plan -refresh-only` |
| `terraform apply -refresh-only` | Menyelaraskan file state agar mengikuti kondisi nyata di cloud (menerima drift). | `terraform apply -refresh-only` |
| `terraform plan -refresh=false` | Skip pengecekan ke Cloud API, hanya bandingkan HCL vs cache state (lebih cepat untuk state raksasa). | `terraform plan -refresh=false` |
| `terraform import <addr> <id>` | Memasukkan resource cloud yang sudah ada ke dalam state (alternatif modern: blok `import {}`). | `terraform import aws_s3_bucket.logs my-existing-bucket` |
| `terraform plan -generate-config-out=<file>` | Auto-generate kode HCL otomatis dari blok `import {}` (TF >= 1.5). | `terraform plan -generate-config-out=generated.tf` |

---

### 1.4. Inspeksi, Output, Providers, Testing, & Workspaces

| Perintah | Fungsi | Contoh Penggunaan |
| :--- | :--- | :--- |
| `terraform output` | Menampilkan semua nilai output dari state. | `terraform output` |
| `terraform output -raw <nama>` | Mengambil nilai string mentah tanpa tanda kutip (enak untuk bash/CI). | `IP=$(terraform output -raw web_public_ip)` |
| `terraform output -json` | Output dalam format JSON (enak diproses `jq`). | `terraform output -json \| jq -r '.subnet_ids.value[]'` |
| `terraform show` | Menampilkan seluruh isi state saat ini atau isi file binary `tfplan`. | `terraform show` / `terraform show -json tfplan \| jq .` |
| `terraform providers` | Menampilkan daftar provider yang dibutuhkan root & semua child modules. | `terraform providers` |
| `terraform providers lock` | Membuat/memperbarui checksum `.terraform.lock.hcl` lintas OS/arsitektur. | `terraform providers lock -platform=linux_amd64 -platform=darwin_arm64` |
| `terraform modules` | Menginspeksi struktur & sumber module proyek (TF >= 1.11). | `terraform modules -json` |
| `terraform console` | REPL interaktif untuk menguji ekspresi & fungsi HCL (misal `cidrsubnet()`, `merge()`). | `terraform console` |
| `terraform graph` | Menghasilkan graf dependensi resource (format DOT / Graphviz, atau Mermaid di TF >= 1.16). | `terraform graph \| dot -Tsvg > graph.svg` |
| `terraform test` | Menjalankan automated unit/integration test (`*.tftest.hcl`, TF >= 1.6). | `terraform test -verbose` |
| `terraform workspace list/new/select/show/delete` | Mengelola workspace (state terpisah di backend yang sama). | `terraform workspace new staging` / `terraform workspace select prod` |
| `terraform login` / `logout` | Autentikasi CLI ke HCP Terraform atau Private Registry. | `terraform login` |
| `terraform version` | Menampilkan versi Terraform CLI dan seluruh provider terpasang. | `terraform version -json` |

---

### 1.5. Environment Variables Penting

| Env Variable | Fungsi & Contoh |
| :--- | :--- |
| `TF_VAR_<nama>` | Mengisi input variable tanpa `-var` (`export TF_VAR_db_password="secret"`). |
| `TF_LOG` | Level logging debugging: `TRACE`, `DEBUG`, `INFO`, `WARN`, `ERROR`. |
| `TF_LOG_CORE` / `TF_LOG_PROVIDER` | Pisahkan level log khusus Core atau khusus Provider saja. |
| `TF_LOG_PATH` | Simpan log debug ke file (`export TF_LOG_PATH=./tf-debug.log`). |
| `TF_IN_AUTOMATION=true` | Output lebih ringkas & bersih untuk pipeline CI/CD. |
| `TF_CLI_ARGS` / `TF_CLI_ARGS_plan` | Menambahkan flag default otomatis ke semua/spesifik perintah CLI. |
| `TF_DATA_DIR` | Mengubah lokasi folder `.terraform` (default `./.terraform`). |
| `TF_PLUGIN_CACHE_DIR` | Menyimpan cache binary provider bersama antar proyek agar `init` sangat cepat (`~/.terraform.d/plugin-cache`). |

---

## 2. Resep Cepat Skenario Operasional Harian

```bash
# 1. Pipeline CI/CD standar yang aman (Plan lalu Apply tepat sesuai Plan)
terraform fmt -check -recursive
terraform init -input=false
terraform validate
terraform plan -input=false -out=tfplan
terraform apply -input=false tfplan

# 2. Cek apakah ada perubahan manual (drift) di Cloud Console tanpa mengubah apa pun
terraform plan -refresh-only

# 3. Paksa buat ulang (recreate) 1 VM/container yang bermasalah tanpa menyentuh resource lain
terraform apply -replace='module.compute.aws_instance.app["web-1"]'

# 4. Perbaiki error checksum .terraform.lock.hcl antara macOS developer & Linux CI runner
terraform providers lock \
  -platform=linux_amd64 \
  -platform=linux_arm64 \
  -platform=darwin_arm64 \
  -platform=darwin_amd64

# 5. Migrasi Local State ke Remote Backend (S3/GCS/Azure/GitLab)
cp terraform.tfstate terraform.tfstate.bak
terraform init -migrate-state
terraform plan   # Pastikan "No changes"

# 6. Debug error API cloud secara detail ke file log
TF_LOG_PROVIDER=DEBUG TF_LOG_PATH=./provider-debug.log terraform apply
```

---

## 3. Sejarah Versi Terraform & Update Produk (0.12 s/d 1.16)

### 3.1. Tonggak Versi Pra-1.0 (Fondasi Modern)

| Versi | Rilis | Perubahan Utama |
| :--- | :--- | :--- |
| **0.12** | Mei 2019 | **HCL2**: ekspresi first-class (tanpa `${...}` di mana-mana), `for` expression, `dynamic` blocks, tipe data kompleks. |
| **0.13** | Agu 2020 | Meta-argument `count`, `for_each`, dan `depends_on` resmi didukung pada blok **`module`**. |
| **0.14** | Des 2020 | Dependency Lock File (`.terraform.lock.hcl`) dan flag `sensitive = true` untuk input variables. |
| **0.15** | Apr 2021 | Flag `terraform apply -replace=...` sebagai pengganti `terraform taint`, dukungan `sensitive()`/`nonsensitive()`. |

---

### 3.2. Linimasa Terraform 1.x (Era *Compatibility Promise*)

Mulai **Terraform 1.0**, HashiCorp memberikan **v1.x Compatibility Promise**: konfigurasi dan state pada versi 1.x dijamin tetap kompatibel ke depan sepanjang seluruh siklus rilis 1.x.

| Versi | Rilis | Update & Fitur Utama |
| :--- | :--- | :--- |
| **1.0** | Jun 2021 | Rilis stabil dengan *v1.0 Compatibility Promise* untuk konfigurasi, state, dan CLI workflow. |
| **1.1** | Des 2021 | Blok deklaratif **`moved {}`** untuk me-refactor/rename resource & module tanpa destroy-recreate dan tanpa `terraform state mv` manual. |
| **1.2** | Mei 2022 | Blok **`precondition`** & **`postcondition`** di dalam `lifecycle` dan `output` untuk validasi kontrak runtime; `replace_triggered_by`. |
| **1.3** | Sep 2022 | **Optional object type attributes** dengan nilai default (`optional(string, "default")`), sangat mempermudah variabel module bertipe `object`. |
| **1.4** | Mar 2023 | Built-in resource **`terraform_data`** (pengganti resmi `null_resource` tanpa perlu install provider tambahan). |
| **1.5** | Jun 2023 | Blok deklaratif **`import {}`**, auto-generate kode (`terraform plan -generate-config-out=`), dan blok **`check {}`** untuk continuous assertions.<br>*(Catatan lisensi: Pada Agu 2023 / 1.5.6+, HashiCorp mengubah lisensi dari MPL 2.0 ke **BSL 1.1**, yang memicu lahirnya fork open-source **OpenTofu** di bawah Linux Foundation).* |
| **1.6** | Okt 2023 | Framework native **`terraform test`** (`*.tftest.hcl`) untuk unit & integration testing module Terraform tanpa tool eksternal. |
| **1.7** | Jan 2024 | Blok deklaratif **`removed {}`** (melepas resource dari state tanpa destroy di cloud via kode Git) & **provider mocking** di `terraform test`. |
| **1.8** | Apr 2024 | **Provider-defined functions** (`provider::aws::arn_parse(...)`, `provider::kubernetes::manifest_decode(...)`) sehingga provider bisa membawa fungsi bawaan sendiri. |
| **1.9** | Jun 2024 | **Cross-variable validation** (blok `validation` di `variable` kini bisa mereferensikan variabel lain & `locals`), fungsi `templatestring()`, dan peningkatan `check` & `terraform test`. |
| **1.10** | Nov 2024 | **Ephemeral Values & Ephemeral Resources** (`ephemeral = true` pada variable/output & blok `ephemeral "..." {}`): data rahasia/token sementara **tidak pernah ditulis ke file State**! Juga memperkenalkan native S3 lockfile (eksperimental) dan optimasi memori/performa plan. |
| **1.11** | Feb 2025 | **Write-Only Arguments (`_wo`)** pada managed resources (mengirim password/secret ke cloud API tanpa menyimpannya ke state!), **Native S3 State Locking (`use_lockfile = true`) GA** (tidak perlu tabel DynamoDB lagi!), perintah baru `terraform modules -json`, serta `state_key` pada `terraform test`. |
| **1.12** | Mei 2025 | Stabilisasi alur *ephemeral* & *write-only*, peningkatan pesan error/diagnostik instalasi provider, dan optimasi performa workspace skala besar. |
| **1.13** | Agu 2025 | Peningkatan integrasi CLI untuk **Terraform Stacks** (orkestrasi multi-komponen & multi-environment secara paralel) dan perbaikan evaluasi graph validasi variabel. |
| **1.14** | Nov 2025 | Penyempurnaan orkestrasi HCP Terraform, dukungan lanjutan untuk *deferred actions* pada graph `for_each`/`count` kompleks, dan *security hardening* toolchain. |
| **1.15** | Apr 2026 | **Dynamic Module Sources & Versions** (atribut `source`/`version` pada module kini bisa dinamis), atribut **`const = true`** pada variable agar bisa dievaluasi saat `init`, atribut **`deprecated`** pada variable & output untuk memberi peringatan ke pengguna module, dukungan `aws login` di S3 backend, serta binary resmi Windows ARM64. |
| **1.16** | Agu 2026 | **Action Events `before_destroy` & `after_destroy`** + `on_failure` (`halt`/`taint`/`continue`) untuk operasi imperatif aman saat teardown (misal final DB backup/deregister CMDB), blok **`import {}` kini didukung di dalam Child Modules**, `lifecycle { destroy = false }`, **`terraform graph` mendukung output Mermaid**, serta flag **`-json`** pada `terraform state show` dan `terraform workspace list`. |

---

### 3.3. Update Ekosistem & Produk HashiCorp Terraform (IBM)

Selain evolusi CLI Core, HashiCorp (yang resmi menjadi bagian dari **IBM**) merilis beberapa pembaruan produk besar di sekitar Terraform:

1. **Rebranding Terraform Cloud → HCP Terraform**: Seluruh layanan SaaS Terraform kini disatukan ke dalam **HashiCorp Cloud Platform (HCP)** dengan model harga berbasis **RUM (*Resources Under Management*)**, bukan per jumlah user (*unlimited users*).
2. **Terraform Stacks**: Paradigma orkestrasi tingkat atas untuk mengelola banyak komponen + banyak environment (`dev`/`staging`/`prod`) + banyak region secara terkoordinasi dengan *deployment rules* otomatis tanpa perlu wrapper eksternal.
3. **Terraform Actions**: Kemampuan mengeksekusi aksi operasional (*day-2 operations* seperti restart service, backup database sebelum destroy, atau trigger Ansible/Lambda) secara terintegrasi dalam lifecycle Terraform.
4. **No-Code Provisioning**: Fitur HCP Terraform yang memungkinkan tim Platform mempublikasikan *Golden Module* sebagai formulir self-service agar developer bisa membuat infrastruktur tanpa menulis kode HCL sama sekali.
5. **Drift Detection & Continuous Validation**: Pengecekan berkala otomatis terhadap perubahan manual (*drift*) dan kegagalan blok `check {}` lengkap dengan notifikasi Slack/Webhook/Email.
6. **Catatan Lisensi & OpenTofu**: Sejak Agustus 2023, Terraform menggunakan **BSL 1.1 (Business Source License)** — tetap **gratis** untuk pemakaian internal perusahaan maupun komersial biasa, namun melarang pihak ketiga menjualnya ulang sebagai layanan SaaS pesaing HashiCorp. Jika organisasi mewajibkan lisensi open-source murni (OSI-approved), tersedia **OpenTofu** (fork komunitas di bawah Linux Foundation berlisensi MPL 2.0) yang kompatibel dengan sintaks HCL & provider Registry.

---

## 4. Perbedaan Edisi: Community Edition vs HCP Terraform vs Terraform Enterprise

HashiCorp membagi produk Terraform ke dalam **3 jalur utama**:

### 4.1. Ringkasan Tiap Edisi

1. **Terraform Community Edition (CLI Gratis)**
   - **Cara kerja**: Binary `terraform` CLI dijalankan langsung di laptop atau di runner CI/CD milik Anda sendiri (GitHub Actions, GitLab CI, Jenkins, Atlantis).
   - **Lisensi & Biaya**: **$0 / Gratis** (BSL 1.1).
   - **Tanggung jawab Anda**: Anda mengonfigurasi & mengelola sendiri Remote State (S3/GCS/Azure/GitLab/MinIO), state locking, runner CI/CD, RBAC akses cloud, security scanner (`tfsec`/`trivy`/`checkov`), dan audit log.

2. **HCP Terraform — SaaS Dikelola HashiCorp (Dahulu Terraform Cloud)**
   - Control plane terpusat berbasis web + remote execution + managed state. Harga berbasis **RUM (Resources Under Management)** dengan **unlimited users**:
     - **Free Tier ($0)**: Hingga **500 managed resources**, 1 concurrent run, managed remote state + locking, integrasi VCS (GitHub/GitLab/Bitbucket), Private Module Registry, dan 1 policy set dasar.
     - **Essentials (~$0.10 / resource / bulan)**: Pay-as-you-go di atas 500 resources, manajemen tim lebih baik, RBAC dasar, dan dukungan standar.
     - **Standard (~$0.47 / resource / bulan)**: Unlimited Policy-as-Code (**Sentinel / OPA**), **Run Tasks** (integrasi security scanner mid-run), **Cost Estimation**, **SSO/SAML**, **Team RBAC granular**, dan **Self-Hosted Agents** (untuk deploy ke jaringan privat).
     - **Plus (~$0.99 / resource / bulan)**: Menambahkan **Drift Detection & Continuous Validation**, **No-Code Provisioning**, **Audit Log Streaming**, concurrency lebih tinggi, dan fitur enterprise scale (termasuk Terraform Stacks & governance penuh).

3. **Terraform Enterprise (Self-Hosted Edition)**
   - **Cara kerja**: Instalasi penuh platform HCP Terraform **di dalam data center / private cloud / Kubernetes / VM milik Anda sendiri** (termasuk dukungan lingkungan **air-gapped / tanpa internet**).
   - **Biaya**: Kontrak tahunan *custom enterprise*.
   - **Keunggulan**: Mencakup seluruh fitur kasta tertinggi (Policy-as-Code, Drift Detection, No-Code, SSO/SAML, **SCIM user provisioning**, **Audit Log Streaming**, Private Registry) + **kendali penuh atas residensi data**, penyimpanan state di database/object storage internal Anda, **BYOK (Bring Your Own Encryption Keys)**, dan SLA enterprise.

---

### 4.2. Matriks Perbandingan Lengkap

| Dimensi / Fitur | Community Edition (CLI) | HCP Terraform (Free) | HCP Terraform (Essentials / Standard / Plus) | Terraform Enterprise (Self-Hosted) |
| :--- | :--- | :--- | :--- | :--- |
| **Lokasi Hosting** | Laptop / CI/CD Sendiri | SaaS (HashiCorp) | SaaS (HashiCorp) + opsi Self-Hosted Agent | Self-Hosted (On-Prem / Private Cloud / Air-Gapped) |
| **Model Biaya** | Gratis (BSL 1.1) | **$0** (maks 500 RUM) | Usage-based per RUM (~$0.10 – $0.99+/bln) | Kontrak tahunan Enterprise |
| **Batas Pengguna (Users)** | Unlimited | Unlimited | Unlimited | Unlimited (+ SCIM Auto-Provisioning) |
| **Remote State & Locking** | Setup manual (S3/GCS/Azure/GitLab/MinIO) | Managed bawaan | Managed bawaan | Managed di storage internal Anda |
| **Remote Execution (Runner)** | Pakai CI/CD sendiri (GitHub/GitLab/Jenkins) | Ya (1 concurrent run) | Ya (multi-concurrency + private agent) | Ya (skala cluster internal Anda) |
| **VCS Integration (PR Plan/Apply)** | Setup manual di CI/CD | Native (GitHub/GitLab/Bitbucket/Azure DevOps) | Native + workflow lanjutan | Native (termasuk VCS On-Premise) |
| **Private Module & Provider Registry** | Tidak ada (pakai Git/Artifactory/GitLab) | Termasuk | Termasuk | Termasuk (sepenuhnya internal) |
| **Team Management & Granular RBAC** | Eksternal (via Git & Cloud IAM) | Dasar | Ya (Granular per Project/Workspace) | Ya (Penuh + SAML/SSO + SCIM) |
| **Policy-as-Code (Sentinel / OPA)** | Tidak bawaan (pakai OPA/Checkov di CI) | Terbatas (1 policy set) | Unlimited (Standard & Plus) | Unlimited |
| **Cost Estimation & Run Tasks** | Eksternal (Infracost / Trivy di CI) | Tidak | Ya (Standard & Plus) | Ya |
| **Drift Detection & Continuous Validation** | Buat cron job `plan -refresh-only` sendiri | Tidak | Ya (Plus) | Ya |
| **No-Code Self-Service Provisioning** | Tidak | Tidak | Ya (Plus) | Ya |
| **Audit Log Streaming & Compliance** | Tidak bawaan | Terbatas | Ya (Standard / Plus) | Ya (Penuh ke SIEM internal) |
| **Data Residency / Air-Gapped / BYOK** | Penuh (karena Anda host semuanya) | Tidak (SaaS publik) | Tidak (SaaS publik) | **Ya (100% di infrastruktur Anda)** |

---

## 5. Panduan Memilih Edisi yang Tepat

| Profil Tim / Organisasi | Rekomendasi Edisi | Alasan Utama |
| :--- | :--- | :--- |
| **Individu, Startup, atau Tim DevOps dengan CI/CD matang** | **Terraform Community Edition** + Remote State (S3/GCS/Azure/GitLab) + GitHub Actions / GitLab CI / Atlantis | Biaya $0, fleksibilitas penuh, tidak terkunci pada biaya per-RUM saat jumlah resource membengkak. |
| **Tim kecil (< 500 resources) ingin cepat tanpa setup backend & CI** | **HCP Terraform Free Tier** | Gratis, langsung dapat Remote State + Locking + VCS trigger + Private Registry dalam hitungan menit. |
| **Perusahaan menengah–besar yang butuh Governance & Self-Service cepat** | **HCP Terraform Standard / Plus** | Policy-as-Code (Sentinel/OPA), Drift Detection otomatis, SSO, dan No-Code Provisioning tanpa merawat server control plane sendiri. |
| **Perbankan, Pemerintahan, BUMN, atau Regulasi Ketat (OJK / Air-Gapped)** | **Terraform Enterprise (Self-Hosted)** | Wajib kontrol penuh atas data residency, penyimpanan internal, BYOK encryption, audit log SIEM, dan dukungan jaringan tanpa internet. |
| **Organisasi yang mewajibkan 100% lisensi Open-Source (OSI-approved)** | **OpenTofu** (Community / Linux Foundation) | Lisensi MPL 2.0, kompatibel penuh dengan HCL & ekosistem provider, ditambah fitur komunitas seperti *client-side state encryption*. |
