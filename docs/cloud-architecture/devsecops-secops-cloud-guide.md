# Panduan Lengkap DevSecOps & SecOps di Multi-Cloud (AWS, GCP, Azure, & OCI)

Panduan komprehensif membangun dan mengoperasikan keamanan cloud modern secara menyeluruh — menggabungkan **DevSecOps** (*Shift-Left Preventive Security* di CI/CD & IaC) dan **SecOps / Cloud SOC** (*Runtime Detection, SIEM/SOAR, & Automated Incident Response*) di **AWS, GCP, Azure, dan OCI**.

---

## Daftar Isi

1. [Perbedaan & Sinergi DevSecOps vs SecOps](#1-perbedaan--sinergi-devsecops-vs-secops)
2. [Matriks Layanan Native DevSecOps & SecOps (AWS vs GCP vs Azure vs OCI)](#2-matriks-layanan-native-devsecops--secops-aws-vs-gcp-vs-azure-vs-oci)
3. [Arsitektur Pipeline DevSecOps (7 Security Gates + Open-Source Stack)](#3-arsitektur-pipeline-devsecops-7-security-gates--open-source-stack)
4. [Arsitektur SecOps / Cloud SOC: SIEM, SOAR, & Runtime eBPF (Falco)](#4-arsitektur-secops--cloud-soc-siem-soar--runtime-ebpf-falco)
5. [5 Playbook Incident Response & Auto-Remediation Nyata di Cloud](#5-5-playbook-incident-response--auto-remediation-nyata-di-cloud)
6. [Continuous Compliance (CIS, ISO 27001, PCI-DSS, OJK, & UU PDP)](#6-continuous-compliance-cis-iso-27001-pci-dss-ojk--uu-pdp)
7. [Metrik & KPI Keberhasilan DevSecOps & SecOps](#7-metrik--kpi-keberhasilan-devsecops--secops)

---

## 1. Perbedaan & Sinergi DevSecOps vs SecOps

```text
+-------------------------------------------------------+      +-------------------------------------------------------+
|          DEVSECOPS (Preventive / Shift-Left)          |      |         SECOPS / CLOUD SOC (Detective & Response)     |
|     "Cegah celah keamanan SEBELUM masuk produksi"     | ===> |    "Deteksi, isolasi, & pulihkan ancaman REAL-TIME"   |
|                                                       |      |                                                       |
|  • Threat Modeling (STRIDE) & Architecture Review     |      |  • CSPM & Continuous Compliance Monitoring            |
|  • Secret Scan, SAST, SCA/SBOM, IaC VA Scan, DAST     |      |  • Cloud Threat Detection (GuardDuty/SCC/Defender/CG) |
|  • Container Image Scan, Signing (Cosign), Admission  |      |  • SIEM Log Correlation & Threat Hunting              |
|  • Guardrails (SCP / Org Policy / Azure Policy)       | <=== |  • Runtime eBPF (Falco), SOAR Auto-Remediation, & IR  |
+-------------------------------------------------------+      +-------------------------------------------------------+
                   ▲                                                                      │
                   └──────────────────── Feedback Loop (Post-Mortem -> Rule Baru di CI) ──┘
```

- **DevSecOps**: Memastikan kode aplikasi, library pihak ketiga, container image, dan template IaC sudah bersih dari kerentanan kritis *sebelum* di-deploy.
- **SecOps**: Mengasumsikan selalu ada kemungkinan celah baru (*zero-day*, akun bocor, *misconfiguration* manual, atau serangan DDoS), sehingga fokus pada pemantauan 24/7, deteksi dini (*MTTD*), isolasi cepat, forensik, dan perbaikan otomatis (*SOAR*).

---

## 2. Matriks Layanan Native DevSecOps & SecOps (AWS vs GCP vs Azure vs OCI)

| Domain Keamanan | AWS | GCP | Azure | OCI (Oracle Cloud) |
| :--- | :--- | :--- | :--- | :--- |
| **Threat Detection (Cloud IDS/Behavior)** | **Amazon GuardDuty** | **Security Command Center (Event Threat Detection)** | **Microsoft Defender for Cloud** | **OCI Cloud Guard** |
| **CSPM & Compliance Posture** | **AWS Security Hub** + AWS Config | **Security Command Center (SCC)** + Org Policy | **Defender CSPM** + Azure Policy | **OCI Cloud Guard** + **Security Zones** |
| **Vulnerability Management (VM & Image)** | **Amazon Inspector** | **Artifact Analysis** + OS Config VM Manager | **Defender Vulnerability Management** | **OCI Vulnerability Scanning Service (VSS)** |
| **SIEM & SOAR** | **Amazon Security Lake** (+ OpenSearch/Splunk/Sentinel) + EventBridge/Lambda | **Google SecOps** *(Chronicle SIEM + SOAR)* | **Microsoft Sentinel** (Native SIEM + Logic Apps SOAR) | **OCI Logging Analytics** + Service Connector Hub → SIEM + OCI Functions |
| **Data Security & PII Discovery (DLP)** | **Amazon Macie** | **Sensitive Data Protection** *(Cloud DLP)* | **Microsoft Purview** | **OCI Data Safe** |
| **KMS & Secret Management** | AWS KMS + Secrets Manager | Cloud KMS + Secret Manager | Azure Key Vault (HSM/Keys/Secrets) | OCI Vault (HSM/Keys/Secrets) |
| **WAF & DDoS Protection** | AWS WAF v2 + Shield (Standard/Advanced) | Google Cloud Armor | Azure WAF + DDoS Protection | OCI WAF + Always-On DDoS |
| **Identity Security / Zero-Trust** | IAM Access Analyzer + Identity Center | IAM Recommender + BeyondCorp/IAP | **Entra ID Protection + PIM (JIT)** | OCI IAM Domains + Bastion |
| **Audit & Network Forensics Logs** | CloudTrail + VPC Flow Logs + Route 53 Query Logs | Cloud Audit Logs + VPC Flow Logs | Azure Activity Log + NSG Flow Logs | OCI Audit + VCN Flow Logs |

---

## 3. Arsitektur Pipeline DevSecOps (7 Security Gates + Open-Source Stack)

Setiap perubahan kode & infrastruktur idealnya melewati **7 lapisan *Security Gate*** otomatis di CI/CD (GitHub Actions / GitLab CI / Jenkins):

| Tahap | Jenis Pemeriksaan | Apa yang Dicegah? | Tool Open-Source Terbaik | Alternatif Komersial |
| :--- | :--- | :--- | :--- | :--- |
| **1. Design** | **Threat Modeling (STRIDE)** | Cacat desain arsitektur sebelum 1 baris kode ditulis | OWASP Threat Dragon | IriusRisk |
| **2. Pre-Commit / Git** | **Secret Scanning** | Hardcoded API key, DB password, private key masuk Git | **Gitleaks**, **TruffleHog** | GitHub Secret Scanning, GitGuardian |
| **3. Source Code** | **SAST** (*Static App Security Testing*) | SQL Injection, XSS, SSRF, insecure crypto di source code | **Semgrep**, **CodeQL**, **SonarQube CE** | Snyk Code, Checkmarx, Veracode |
| **4. Dependencies** | **SCA & SBOM** (*Software Composition Analysis*) | Library npm/pip/Maven/Go rentan CVE (misal Log4Shell) | **Trivy**, **Grype**, **Syft** (SBOM), OWASP Dep-Track | Snyk Open Source, Mend |
| **5. Infrastructure** | **IaC VA & Policy-as-Code** | S3 publik, port 22 terbuka, disk unencrypted, IAM `*:*` | **Trivy**, **Checkov**, **OPA/Conftest**, **TFLint** | Snyk IaC, Wiz, Prisma Cloud |
| **6. Container & Supply Chain** | **Image VA Scan + Signing + Admission Control** | OS CVE di Docker image, image tak bertanda tangan masuk K8s | **Trivy**, **Sigstore Cosign**, **Kyverno / OPA Gatekeeper** | Aqua, Wiz, Sysdig |
| **7. Staging Runtime** | **DAST** (*Dynamic App Security Testing*) | Celah runtime HTTP, broken auth, header keamanan hilang | **OWASP ZAP**, **Nuclei** | Burp Suite Enterprise, Invicti |

### Contoh Alur Supply Chain Security Modern (Image Sign + K8s Verify)
```bash
# 1. Di CI/CD: Scan image & hasilkan SBOM (SPDX/CycloneDX)
trivy image --severity HIGH,CRITICAL --exit-code 1 registry.company.com/api:1.4.2
syft registry.company.com/api:1.4.2 -o cyclonedx-json > sbom.json

# 2. Tanda tangani image secara kriptografis dengan Sigstore Cosign (keyless OIDC atau KMS)
cosign sign --key awskms:///alias/ci-signing-key registry.company.com/api:1.4.2

# 3. Di Kubernetes: Kyverno ClusterPolicy MENOLAK semua Pod yang image-nya tidak bertanda tangan resmi!
```

---

## 4. Arsitektur SecOps / Cloud SOC: SIEM, SOAR, & Runtime eBPF (Falco)

```text
[ Sumber Telemetri Multi-Cloud & K8s ]
 ├── Audit Logs (CloudTrail / Cloud Audit / Activity Log / OCI Audit)
 ├── Network Logs (VPC/VNet/VCN Flow Logs, DNS Query Logs, WAF Logs)
 ├── Cloud Security Alerts (GuardDuty / SCC / Defender / Cloud Guard)
 └── Runtime Linux & K8s eBPF (Falco / Tetragon)
           │
           ▼
+---------------------------------------------+       +-----------------------------------------+
| 1. Immutable Log Archive (WORM / ObjectLock)|       | 2. SIEM (Central Correlation & Alerting)|
|    (Akun Security terpisah — anti-tamper!)  |       |    Microsoft Sentinel / Google SecOps / |
+---------------------------------------------+       |    Splunk / Wazuh (Open-Source)         |
                                                      +--------------------+--------------------+
                                                                           │ (Trigger Alert Kritis)
                                                                           ▼
                                                      +-----------------------------------------+
                                                      | 3. SOAR (Auto-Remediation & Ticketing)  |
                                                      |    EventBridge+Lambda / Logic Apps /    |
                                                      |    Cloud Functions / Shuffle SOAR       |
                                                      +-----------------------------------------+
```

### Runtime Threat Detection di Kubernetes & Linux dengan **Falco (Open-Source CNCF)**
Scanner statis (Trivy/Checkov) hanya melihat *sebelum* aplikasi berjalan. Untuk mendeteksi serangan **saat aplikasi sedang berjalan (*runtime*)** di EKS/GKE/AKS/OKE, jalankan **Falco** (berbasis Linux **eBPF**):
- Mendeteksi secara *real-time* jika ada proses mencurigakan di dalam Pod:
  - Seseorang membuka shell interaktif (`bash`/`sh`) di container produksi.
  - Aplikasi membaca file sensitif (`/etc/shadow`, `/var/run/secrets/kubernetes.io/serviceaccount/token`).
  - Container mencoba mengunduh malware (`curl`/`wget`) atau membuat koneksi *outbound* ke IP C2/cryptominer.
- Alert Falco langsung dikirim via **Falcosidekick** ke **SIEM + Slack/PagerDuty** (bahkan bisa otomatis membunuh Pod bermasalah atau mengisolasi *NetworkPolicy*!).

---

## 5. 5 Playbook Incident Response & Auto-Remediation Nyata di Cloud

Mengikuti standar **NIST SP 800-61** (*Preparation → Detection & Analysis → Containment, Eradication & Recovery → Post-Incident Activity*):

### Playbook 1: Kebocoran Kredensial Cloud / IAM Access Key Compromise
- **Deteksi**: GuardDuty (`UnauthorizedAccess:IAMUser/InstanceCredentialExfiltration`), SCC, Entra ID Risky Sign-In, atau alert Gitleaks/GitHub.
- **Containment (Otomatis/Cepat)**:
  1. **Nonaktifkan segera** Access Key (`Deactivate`) atau pasang inline **Explicit Deny All** policy pada IAM User/Role terkait (plus *Revoke Active Sessions* untuk membatalkan token STS aktif!).
  2. Cek apakah penyerang sempat membuat *persistence* (IAM User baru, Access Key kedua, Lambda/Cron tersembunyi, atau mengubah Trust Policy).
- **Forensik & Recovery**: Analisis seluruh event `userIdentity` di CloudTrail / Cloud Audit Logs selama 72 jam terakhir → hapus resource ilegal → rotasi seluruh secret yang sempat diakses → migrasi ke OIDC/Managed Identity agar tidak terulang.

---

### Playbook 2: Object Storage Bucket Tidak Sengaja Dibuka Publik
- **Deteksi**: AWS Config (`s3-bucket-public-read-prohibited`) / EventBridge, OCI Cloud Guard Detector, Azure Policy, atau GCP SCC.
- **Auto-Remediation (SOAR < 30 detik)**:
  - Lambda / Cloud Function / OCI Responder otomatis mengeksekusi **`PutPublicAccessBlock`** (menutup akses publik kembali), lalu mengirim alert ke Slack `#secops-alerts` beserta identitas pelaku (`principalId`) dari Audit Log untuk klarifikasi.

---

### Playbook 3: VM / EC2 / Pod Terinfeksi Malware atau Cryptominer
- **Deteksi**: GuardDuty (`CryptoCurrency:EC2/BitcoinTool`), Defender for Servers, Cloud Guard, atau Falco runtime alert.
- **ATURAN EMAS FORENSIK**: **JANGAN langsung men-terminate / menghapus VM atau Pod** karena seluruh bukti memori (*RAM*) dan proses aktif akan hilang!
- **Langkah Containment & Forensik**:
  1. **Isolasi Jaringan (*Quarantine*)**: Ganti Security Group / NSG VM ke **`quarantine-sg`** (Deny All Inbound & Deny All Outbound, kecuali akses forensik dari subnet SOC) — komunikasi C2 langsung terputus namun VM tetap hidup.
  2. **Akuisisi Bukti**: Ambil **EBS/Disk Snapshot** dan **Memory Dump** lalu salin ke akun **Security Forensics** yang terisolasi.
  3. **Eradication & Recovery**: Baru setelah bukti diamankan, terminate VM terinfeksi dan bangun ulang VM bersih dari *Golden Image* + IaC (Terraform), lalu tutup celah masuk awalnya (misal CVE library atau port terbuka).

---

### Playbook 4: Serangan L7 Brute-Force / Credential Stuffing / DDoS
- **Deteksi**: Lonjakan *4xx/5xx*, CPU backend naik drastis, atau alert AWS Shield / Cloud Armor / Azure DDoS / OCI WAF.
- **Mitigasi**:
  1. Verifikasi **Origin Protection** aktif (pastikan penyerang tidak mem-bypass WAF langsung ke IP Origin LB).
  2. Perketat **Rate-Based Rule** di WAF pada endpoint target (`/login`, `/otp`, `/search`) dan aktifkan **JS Challenge / CAPTCHA** atau Geo-Restriction sementara.
  3. Tambahkan ASN / rentang IP penyerang ke IP Blocklist sementara; simpan log WAF (yang sudah ter-redaksi `Authorization`/`Cookie`) untuk analisis pasca-insiden.

---

### Playbook 5: Antisipasi & Pemulihan Serangan Ransomware di Cloud
- **Pertahanan Sebelum Terjadi (*Preparation*)**:
  - Aktifkan **Object Lock (WORM — Compliance Mode)** pada bucket backup & snapshot di **Akun Backup/Security terpisah** yang tidak bisa dihapus bahkan oleh admin akun Production!
  - Terapkan **Multi-Party Approval** / SCP larangan menghapus backup vault & KMS key (`kms:ScheduleKeyDeletion`).
- **Pemulihan**: Isolasi akun terdampak → verifikasi integritas backup terakhir yang bersih → rebuild infrastruktur bersih lewat **Landing Zone + Terraform IaC + GitOps** → restore data dari backup *immutable*.

---

## 6. Continuous Compliance (CIS, ISO 27001, PCI-DSS, OJK, & UU PDP)

Daripada mengumpulkan bukti *screenshot* manual sekali setahun menjelang audit, gunakan **Continuous Compliance** bawaan cloud:
- **AWS Security Hub**: Aktifkan standar **AWS Foundational Security Best Practices (FSBP)**, **CIS AWS Foundations Benchmark**, dan **PCI-DSS** — skor kepatuhan dipantau otomatis real-time.
- **GCP Security Command Center**: Aktifkan *Compliance Reports* untuk **CIS, ISO 27001, NIST 800-53, & PCI-DSS**.
- **Microsoft Defender for Cloud**: Aktifkan **Regulatory Compliance Dashboard** berbasis Azure Policy (CIS, ISO 27001, SOC 2, PCI-DSS).
- **OCI Cloud Guard + Security Zones**: Terapkan **CIS OCI Foundations Benchmark** secara *preventive & detective*.
- **Khusus Regulasi Indonesia (OJK & UU PDP)**:
  - **Residensi Data**: Terapkan preventive policy mengunci region Indonesia (Jakarta) / region disetujui.
  - **Pelindungan Data Pribadi (PII)**: Aktifkan **Amazon Macie / GCP DLP / Microsoft Purview / OCI Data Safe** untuk mendeteksi data NIK/KTP/Kartu Kredit yang tidak sengaja tersimpan di bucket tanpa enkripsi atau tanpa klasifikasi.
  - **Retensi Audit Log**: Simpan log audit *immutable* minimal sesuai ketentuan regulasi (umumnya 1–5 tahun di archive storage berbiaya rendah).

---

## 7. Metrik & KPI Keberhasilan DevSecOps & SecOps

| Metrik | Pengertian | Target Praktik Terbaik |
| :--- | :--- | :--- |
| **MTTD (*Mean Time to Detect*)** | Rata-rata waktu dari ancaman terjadi hingga terdeteksi oleh SOC/SIEM. | **< 15 menit** untuk ancaman kritis |
| **MTTC (*Mean Time to Contain*)** | Waktu dari deteksi hingga ancaman berhasil diisolasi (revoke key / quarantine VM). | **< 15 menit** (atau **< 1 menit** dengan SOAR!) |
| **MTTR (*Mean Time to Remediate CVE*)** | SLA perbaikan kerentanan yang ditemukan scanner (SAST/SCA/Image/Inspector). | **Critical**: ≤ 24–72 jam; **High**: ≤ 7–14 hari; **Medium**: ≤ 30 hari |
| **CSPM Compliance Score** | Persentase kontrol keamanan (CIS/FSBP) yang berstatus `PASSED` di Production. | **≥ 90%–95%** (dan **0** temuan Critical terbuka) |
| **Secret Leak Rate** | Jumlah secret/API key yang lolos hingga ke repositori Git atau publik. | **0** (diblokir di pre-commit & CI oleh Gitleaks) |
| **IaC Security Gate Coverage** | Persentase repositori Terraform/CloudFormation/Bicep yang wajib lolos VA scan di PR. | **100%** untuk seluruh repo Production |
