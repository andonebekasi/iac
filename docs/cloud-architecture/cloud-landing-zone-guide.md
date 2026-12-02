# Panduan Lengkap Cloud Landing Zone (AWS + AWS Control Tower, GCP, Azure, OCI, & Tencent Cloud)

Panduan arsitektur enterprise mengenai **Cloud Landing Zone** — fondasi multi-account/multi-environment yang aman, terstandarisasi, dan patuh regulasi (seperti OJK/ISO 27001/UU PDP) — mencakup **deep-dive AWS Control Tower**, arsitektur Landing Zone di **GCP**, **Azure**, **OCI**, dan **Tencent Cloud**, perbandingan lintas 5 cloud, contoh guardrail nyata, serta roadmap implementasi.

---

## Daftar Isi

1. [Apa Itu Cloud Landing Zone & 6 Pilar Utamanya](#1-apa-itu-cloud-landing-zone--6-pilar-utamanya)
2. [Deep Dive: AWS Landing Zone & AWS Control Tower](#2-deep-dive-aws-landing-zone--aws-control-tower)
3. [Google Cloud (GCP) Landing Zone](#3-google-cloud-gcp-landing-zone)
4. [Microsoft Azure Landing Zone (ALZ / CAF)](#4-microsoft-azure-landing-zone-alz--caf)
5. [Oracle Cloud Infrastructure (OCI) Landing Zone](#5-oracle-cloud-infrastructure-oci-landing-zone)
6. [Tencent Cloud Landing Zone](#6-tencent-cloud-landing-zone)
7. [Matriks Perbandingan Landing Zone di 5 Cloud](#7-matriks-perbandingan-landing-zone-di-5-cloud)
8. [Roadmap Implementasi & Checklist Validasi Landing Zone](#8-roadmap-implementasi--checklist-validasi-landing-zone)

---

## 1. Apa Itu Cloud Landing Zone & 6 Pilar Utamanya

**Cloud Landing Zone** adalah lingkungan fondasi cloud (*multi-account / multi-project / multi-subscription*) yang sudah dikonfigurasi terlebih dahulu dengan **keamanan, jaringan, identitas, logging, dan tata kelola (governance)** berbasis *best practice* sebelum satu pun beban kerja aplikasi di-deploy ke dalamnya.

Analogi sederhananya: **Landing Zone adalah "kota terencana"** (sudah ada jalan raya, listrik, gerbang keamanan, CCTV, dan zonasi perumahan vs industri), sedangkan **aplikasi Anda adalah gedung-gedung** yang dibangun di atas kavling tersebut.

### 6 Pilar Wajib Enterprise Landing Zone

1. **Hierarki & Isolasi (*Blast Radius Containment*)**: Memisahkan akun/project/subscription untuk `Management/Billing`, `Security/Log Archive`, `Shared Network`, `Workloads (Prod vs Non-Prod)`, dan `Sandbox`.
2. **Identity & Access Federation**: SSO terpusat (Entra ID / Okta / Google Workspace), MFA wajib, RBAC berbasis grup/role, nol akun root untuk harian.
3. **Governance & Guardrails**: Kontrol otomatis **Preventive** (cegah sejak awal, misal blokir region luar negeri), **Detective** (deteksi pelanggaran berjalan), dan **Proactive** (periksa template IaC sebelum deploy).
4. **Centralized Security & Immutable Logging**: Seluruh audit log & flow log dari semua akun dikirim ke akun **Log Archive** terpisah yang dikunci (*immutable / WORM*) agar penyerang tidak bisa menghapus jejak.
5. **Centralized Networking (Hub-and-Spoke)**: Koneksi hybrid (VPN/Direct Connect/ExpressRoute), Firewall inspeksi terpusat, Private DNS, dan CIDR non-overlapping.
6. **Account / Project Vending Machine (IaC Factory)**: Pembuatan akun/project/subscription baru beserta baseline keamanan & jaringan berjalan otomatis via **Terraform/Bicep/CloudFormation** dalam hitungan menit.

---

## 2. Deep Dive: AWS Landing Zone & AWS Control Tower

### 2.1. Apa Itu AWS Control Tower?

**AWS Control Tower** adalah layanan *managed* resmi dari AWS untuk **membangun, mengorkestrasi, dan mengoperasikan Multi-Account AWS Landing Zone** secara otomatis di atas kumpulan layanan inti AWS:
- **AWS Organizations** (hierarki OU & Service Control Policies / SCP)
- **AWS IAM Identity Center** (SSO terpusat & Permission Sets)
- **AWS CloudTrail & AWS Config** (audit trail & compliance tracking lintas seluruh akun)
- **AWS Service Catalog** (Account Factory untuk membuat akun baru terstandar)
- **AWS Security Hub & GuardDuty** (delegated administration ke akun Security)

> **Catatan**: AWS Control Tower sendiri **tidak mengenakan biaya lisensi bulanan**; Anda hanya membayar resource AWS yang dipakai di belakangnya (seperti S3 log, AWS Config rules, CloudTrail, dll.).

### 2.2. Arsitektur Hierarki OU & Core Accounts di AWS Control Tower

```text
Root (AWS Organization)
├── Management Account (Billing, Org, Control Tower — JANGAN taruh workload aplikasi!)
│
├── Security OU (Core OU — dibuat otomatis oleh Control Tower)
│   ├── Log Archive Account   (S3 terpusat immutable: CloudTrail + Config Logs semua akun)
│   └── Audit Account         (Delegated Admin: Security Hub, GuardDuty, Inspector, IAM Access Analyzer)
│
├── Infrastructure OU
│   ├── Network Account       (Transit Gateway, AWS Network Firewall, Centralized NAT, Route 53 Resolver)
│   └── Shared Services Acct  (CI/CD Runners, Artifact Registry, Golden AMIs, Active Directory)
│
├── Workloads OU
│   ├── Prod OU               (Account App-A-Prod, Account Core-Insurance-Prod, Account Data-Prod)
│   └── Non-Prod OU           (Account App-A-Dev, Account App-A-UAT)
│
├── Sandbox OU                (Akun eksperimen developer — terisolasi, tanpa akses ke jaringan Corp, budget cap ketat)
└── Suspended OU              (Karantina akun yang akan dinonaktifkan; SCP Deny All!)
```

### 2.3. Tiga Jenis Guardrails (Controls) di AWS Control Tower

| Jenis Control | Mekanisme di Belakang Layar | Contoh Nyata |
| :--- | :--- | :--- |
| **Preventive Controls** | **SCP (Service Control Policies)** & RCP | Memblokir pembuatan resource di luar region `ap-southeast-3` (Jakarta) & `ap-southeast-1` (Singapore); melarang user mematikan CloudTrail atau meninggalkan Organization. |
| **Detective Controls** | **AWS Config Rules** & Security Hub | Mendeteksi bucket S3 publik, volume EBS tidak terenkripsi, atau Security Group membuka port `22`/`3389` ke `0.0.0.0/0` lalu menandai akun sebagai `NON_COMPLIANT`. |
| **Proactive Controls** | **CloudFormation Hooks** (evaluasi pra-deploy) | Memblokir deployment template CloudFormation/IaC *sebelum* resource sempat dibuat jika melanggar aturan enkripsi/keamanan. |

### 2.4. Contoh SCP Guardrail Nyata (Region Restriction + Protect Audit Trail)

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DenyUnapprovedRegions",
      "Effect": "Deny",
      "NotAction": [
        "iam:*",
        "sts:*",
        "organizations:*",
        "route53:*",
        "cloudfront:*",
        "wafv2:*",
        "support:*",
        "budgets:*"
      ],
      "Resource": "*",
      "Condition": {
        "StringNotEquals": {
          "aws:RequestedRegion": ["ap-southeast-3", "ap-southeast-1"]
        }
      }
    },
    {
      "Sid": "ProtectCloudTrailAndConfig",
      "Effect": "Deny",
      "Action": [
        "cloudtrail:StopLogging",
        "cloudtrail:DeleteTrail",
        "config:StopConfigurationRecorder",
        "config:DeleteConfigurationRecorder"
      ],
      "Resource": "*"
    }
  ]
}
```

### 2.5. Account Factory & AFT (Account Factory for Terraform)
Untuk organisasi yang memakai **Terraform**, AWS menyediakan framework resmi **AFT (*Account Factory for Terraform*)**:
- Developer/Platform Engineer mengajukan pembuatan akun baru cukup lewat **Pull Request Git** (menambah blok module `aft_account_request` di repo Terraform).
- Pipeline AFT otomatis memanggil Control Tower Account Factory → membuat akun AWS baru → menempelkan OU & SCP → lalu otomatis menerapkan **Global Customizations** (baseline keamanan, VPC/TGW attachment, IAM role standar) dan **Account Customizations** melalui Terraform!
- *(Untuk tim CloudFormation, tersedia alternatif resmi **CfCT — Customizations for AWS Control Tower**).*

---

## 3. Google Cloud (GCP) Landing Zone

GCP menggunakan **Folders** dan **Projects** (1 Project = batas isolasi billing, IAM, API, dan quota) serta blueprint resmi **`terraform-example-foundation`** (bagian dari *Cloud Foundation Toolkit / CFT*).

### Hierarki Standar GCP Landing Zone
```text
Organization (company.com)
├── fldr-bootstrap            (Project: prj-b-seed — Terraform State GCS & CI/CD Org runner)
├── fldr-common               (Projects: prj-c-logging [Central Audit Logs], prj-c-kms, prj-c-security [SCC])
├── fldr-network              (Projects: prj-n-shared-vpc-prod, prj-n-shared-vpc-nonprod, prj-n-interconnect)
├── fldr-production           (Service Projects per aplikasi/tim — menempel ke Shared VPC Prod!)
├── fldr-non-production       (Service Projects dev/staging — menempel ke Shared VPC Non-Prod)
└── fldr-sandbox              (Project eksperimen terisolasi)
```

### Komponen Kunci GCP Landing Zone
- **Shared VPC**: Tim Network memegang **Host Project** (mengelola VPC, Subnets, Cloud NAT, Firewall, Cloud Interconnect/VPN), sedangkan tim aplikasi hanya menerima **Service Project** dan men-deploy GKE/VM ke subnet yang dibagikan — pemisahan tanggung jawab (*separation of duties*) paling rapi di cloud!
- **Organization Policies (Preventive Guardrails)**:
  - `constraints/gcp.resourceLocations`: batasi resource hanya ke `in:asia-southeast2-locations` (Jakarta) / `asia-southeast1`.
  - `constraints/iam.disableServiceAccountKeyCreation`: **larang total pembuatan JSON key statis** (paksa Workload Identity!).
  - `constraints/compute.vmExternalIpAccess`: blokir Public IP langsung pada VM.
- **Centralized Logging & Security**: Aggregated **Log Sink** di level Organization mengalirkan semua Cloud Audit Logs ke BigQuery/Cloud Storage di `prj-c-logging`, dipantau oleh **Security Command Center (SCC)**.
- **Project Factory**: Module resmi `terraform-google-modules/project-factory/google` untuk vending project baru secara otomatis.

---

## 4. Microsoft Azure Landing Zone (ALZ / CAF)

Microsoft mendokumentasikan arsitektur resmi **Azure Landing Zone (ALZ)** dalam **Cloud Adoption Framework (CAF)** yang tersedia langsung dalam bentuk **Bicep ALZ** dan **Terraform Azure Verified Modules (AVM — `Azure/caf-enterprise-scale`)**.

### Hierarki Management Groups & Subscriptions Azure Landing Zone
```text
Tenant Root Group (Microsoft Entra ID)
└── Contoso (Intermediate Root MG)
    ├── Platform MG (Dikelola Tim Platform Pusat)
    │   ├── Identity MG       (Subscription: Active Directory Domain Services / Entra Kerberos)
    │   ├── Management MG     (Subscription: Centralized Log Analytics Workspace, Automation, Sentinel)
    │   └── Connectivity MG   (Subscription: Hub VNet / Virtual WAN, Azure Firewall, ExpressRoute, Private DNS Resolver)
    │
    ├── Landing Zones MG (Dikelola Tim Aplikasi — "Subscription Democratization")
    │   ├── Corp MG           (Workload internal terhubung ke Hub/On-Prem; Azure Policy blokir Public IP!)
    │   └── Online MG         (Workload publik internet-facing dengan Front Door + WAF)
    │
    ├── Sandbox MG            (Eksperimen tanpa konektivitas ke jaringan Corp)
    └── Decommissioned MG     (Subscription yang akan ditutup; Policy Deny All)
```

### Komponen Kunci Azure Landing Zone
- **Azure Policy (Preventive + Auto-Remediation)**:
  - Effect **`Deny`**: blokir region luar Indonesia/SEA, blokir storage publik, wajibkan TLS 1.2.
  - Effect **`DeployIfNotExists` (DINE)**: otomatis memasang diagnostic settings ke Log Analytics pusat atau mengaktifkan Defender setiap kali resource baru dibuat!
- **Microsoft Entra ID + PIM (Privileged Identity Management)**: Admin tidak memiliki hak `Owner`/`Contributor` permanen (*Zero Standing Access*) — harus meminta elevasi *Just-In-Time* (misal 2 jam dengan approval & MFA).
- **Subscription Vending**: Otomatisasi pembuatan Subscription baru + peering ke Hub VNet + RBAC awal lewat module resmi `Azure/avm-ptn-alz-sub-vending`.

---

## 5. Oracle Cloud Infrastructure (OCI) Landing Zone

Berbeda dari AWS/GCP/Azure yang memisahkan isolasi lewat banyak akun/subscription, **OCI** menggunakan **Compartments** (hingga 6 level hierarki) di dalam satu **Tenancy** sebagai batas isolasi IAM, quota, dan billing yang sangat kuat — namun tetap mendukung multi-tenancy via *OCI Organizations* jika diperlukan.

### Hierarki Standar OCI Landing Zone (CIS OCI Foundations Benchmark)
```text
Root Compartment (Tenancy)
├── cmp-security        (OCI Vault/KMS, Cloud Guard, Bastion, Audit & Logging, Vulnerability Scanning)
├── cmp-network         (Hub VCN, DRG v2, OCI Network Firewall, FastConnect/IPSec VPN, Private DNS)
├── cmp-shared-services (OCI Registry/OCIR, DevOps, Monitoring/Grafana)
├── cmp-workloads
│   ├── cmp-prod        (Spoke VCN Prod, OKE Prod, Autonomous DB / Compute Prod)
│   └── cmp-nonprod     (Spoke VCN Dev/UAT, OKE Non-Prod)
└── cmp-database        (Opsional: isolasi ketat khusus DBA & Autonomous/Exadata DB)
```

### Komponen Kunci OCI Landing Zone
- **OCI Core Landing Zone (Official Open-Source Terraform)**: Framework resmi Oracle (`oci-landing-zones/terraform-oci-core-landingzone`) berbasis konfigurasi deklaratif yang langsung memenuhi **CIS OCI Foundations Benchmark**.
- **OCI Security Zones (Preventive Guardrails Native)**: Menempel pada Compartment `cmp-prod` — secara otomatis **menolak di level API** segala upaya membuat Object Storage publik, database tanpa enkripsi Vault KMS, atau VM di public subnet.
- **OCI Cloud Guard (Detective + Auto-Remediation)**: Mendeteksi miskonfigurasi & aktivitas mencurigakan lintas seluruh Compartment dan dapat otomatis menjalankan *Responder* (misal mencabut akses publik bucket).
- **Service Connector Hub**: Mengalirkan seluruh Audit Logs, VCN Flow Logs, dan Service Logs secara terpusat ke Object Storage archive atau SIEM eksternal.

---

## 6. Tencent Cloud Landing Zone

**Tencent Cloud** menyediakan framework **Enterprise Landing Zone** resmi berbasis **Cloud Organization** + **Terraform Modules** untuk membangun lingkungan multi-account enterprise di Asia/Indonesia (`ap-jakarta` / `ap-singapore`).

### Hierarki Standar Tencent Cloud Landing Zone
```text
Tencent Cloud Organization (Management Account)
├── Security & Governance Node
│   ├── Security Account        (Cloud Security Center, KMS/SSM, Identity & Policy Audit)
│   └── Log Archive Account     (COS Bucket terpusat immutable: CloudAudit / ActionTrail seluruh akun)
├── Infrastructure Node
│   ├── Network Account         (CCN — Cloud Connect Network Hub, Cloud Firewall, Direct Connect, NAT)
│   └── Shared Services Account (TCR Container Registry, CODING/CI-CD, Monitoring)
├── Business / Workloads Node
│   ├── Prod Node               (Member Accounts per aplikasi produksi)
│   └── Non-Prod Node           (Member Accounts dev/staging)
└── Sandbox Node                (Akun eksperimen terisolasi)
```

### Komponen Kunci Tencent Cloud Landing Zone
- **Tencent Cloud Organization & SCP**: Mengelola banyak Member Accounts dalam 1 tagihan konsolidasi dan menerapkan **SCP (Service Control Policies)** sebagai preventive guardrails per Node/OU.
- **CAM (Cloud Access Management) & Identity Center (SSO)**: Federasi SAML 2.0 / OIDC dengan Identity Provider perusahaan (Entra ID/Okta) serta *CAM Role* lintas akun untuk akses aman tanpa static `SecretId/SecretKey`.
- **Cloud Connect Network (CCN)**: Layanan transit hub andalan Tencent Cloud untuk menghubungkan banyak VPC lintas akun dan lintas region dalam arsitektur Hub-and-Spoke terpusat bersama **Tencent Cloud Firewall**.
- **CloudAudit (ActionTrail)**: Diaktifkan di level Organisasi agar seluruh log API dari setiap Member Account otomatis tersimpan di COS bucket pada *Log Archive Account*.

---

## 7. Matriks Perbandingan Landing Zone di 5 Cloud

| Dimensi | AWS (Control Tower) | GCP | Azure (ALZ / CAF) | OCI | Tencent Cloud |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Batas Isolasi Utama** | **AWS Accounts** dalam OUs | **Projects** dalam Folders | **Subscriptions** dalam Management Groups | **Compartments** (dalam Tenancy / Org) | **Member Accounts** dalam Org Nodes |
| **Managed Orchestrator / Blueprint Resmi** | **AWS Control Tower** + AFT / CfCT | **Terraform Example Foundation** (CFT) | **Azure Landing Zone** (Bicep / Terraform AVM) | **CIS OCI Core Landing Zone** (Terraform) | **Tencent Cloud Landing Zone** (Terraform + Org) |
| **Preventive Guardrails** | **SCP** & RCP | **Organization Policies** | **Azure Policy (`Deny`)** | **Security Zones** & IAM Policies | **Organization SCP** |
| **Detective / Auto-Remediation** | AWS Config + Security Hub + GuardDuty | Security Command Center (SCC) | Azure Policy (`Audit`/`DINE`) + Defender for Cloud | **OCI Cloud Guard** (Detector + Responder) | Cloud Security Center + Config |
| **Central Transit Network** | Transit Gateway (TGW) | Shared VPC + NCC | Virtual WAN / Hub VNet + Azure Firewall | DRG v2 + OCI Network Firewall | Cloud Connect Network (CCN) + Cloud Firewall |
| **Central Identity / SSO** | IAM Identity Center | Cloud Identity / Workforce Identity | Microsoft Entra ID + **PIM (JIT)** | OCI IAM Identity Domains | CAM Identity Center / SSO |
| **Account/Env Factory** | Control Tower Account Factory + **AFT** | Terraform **Project Factory** | **Subscription Vending** (AVM) | OCI Landing Zone **OE/Compartment Factory** | Cloud Org Account Factory (Terraform) |

---

## 8. Roadmap Implementasi & Checklist Validasi Landing Zone

### Roadmap Praktis 90 Hari Membangun Landing Zone (Berbasis Terraform)

- **Hari 1–30 (Fondasi & Identitas)**:
  - Tetapkan struktur hierarki OU/Folders/Management Groups/Compartments & standar penamaan + tagging (`CostCenter`, `Environment`, `Owner`).
  - Aktifkan **SSO + MFA** (Entra ID / Okta), amankan akun Root/Management, dan aktifkan **Centralized Immutable Audit Logging** (Log Archive Account).
  - Siapkan **AWS Control Tower** (di AWS) atau repo **Bootstrap Terraform State** (di GCP/Azure/OCI/Tencent).
- **Hari 31–60 (Jaringan & Guardrails Keamanan)**:
  - Bangun **Hub-and-Spoke Network** (CIDR non-overlapping, Centralized Egress/Firewall, Private DNS, Hybrid VPN/Direct Connect).
  - Terapkan **Preventive Guardrails** (region Indonesia/SEA only, block public storage, enforce encryption, protect audit logs) dan **Detective Controls** (CSPM/Security Hub/SCC/Defender/Cloud Guard) yang terhubung ke SIEM/Slack.
- **Hari 61–90 (Account Vending, Golden Modules, & Pilot Workload)**:
  - Aktifkan **Account/Project/Subscription Factory** otomatis via GitOps PR (AFT / Project Factory / Sub Vending).
  - Publikasikan **Golden Terraform Modules** (VPC, IAM/RBAC, Storage, K8s) + CI/CD Security Gate (Trivy/Checkov/OPA).
  - Migrasi/deploy 1 **Pilot Workload** non-prod → prod, lakukan simulasi audit kepatuhan & uji DR, lalu buka layanan *self-service* untuk seluruh tim bisnis.

### Checklist Validasi Landing Zone Siap Produksi
- [ ] Akun Root/Management bebas dari workload aplikasi dan dilindungi Hardware MFA.
- [ ] Seluruh user manusia login via SSO/Federation (nol IAM user lokal ber-password permanen).
- [ ] Audit logs semua akun/project mengalir terpusat ke penyimpanan *immutable* (Object Lock/WORM).
- [ ] Guardrail *Region Restriction* (misal kepatuhan data residency Indonesia) aktif dan teruji (*negative test* gagal membuat resource di region terlarang).
- [ ] Pembuatan akun/project/subscription baru 100% terdokumentasi di Git & otomatis lewat IaC Factory.
- [ ] Budget alerts & tagging compliance policy aktif di seluruh lingkungan (terutama `Sandbox` dan `Non-Prod`).
