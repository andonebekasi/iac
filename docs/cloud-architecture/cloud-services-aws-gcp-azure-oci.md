# Panduan Lengkap Layanan Cloud (AWS, GCP, Azure, & OCI): Pemetaan Service, Fungsi, Config/Setting Wajib, & Use Case

Panduan referensi lintas-cloud yang memetakan layanan inti di **AWS**, **Google Cloud Platform (GCP)**, **Microsoft Azure**, dan **Oracle Cloud Infrastructure (OCI)** — lengkap dengan **fungsi tiap kategori layanan**, **pengaturan (*config/setting*) wajib di produksi**, **blueprint arsitektur use case nyata**, serta **keunggulan masing-masing cloud**.

---

## Daftar Isi

1. [Matriks Pemetaan Layanan Lengkap (AWS vs GCP vs Azure vs OCI)](#1-matriks-pemetaan-layanan-lengkap-aws-vs-gcp-vs-azure-vs-oci)
2. [Detail per Kategori: Fungsi, Config/Setting Wajib, & Use Case](#2-detail-per-kategori-fungsi-configsetting-wajib--use-case)
3. [Konsep Hierarki Akun & Isolasi (Landing Zone) di 4 Cloud](#3-konsep-hierarki-akun--isolasi-landing-zone-di-4-cloud)
4. [4 Blueprint Use Case Arsitektur Produksi](#4-4-blueprint-use-case-arsitektur-produksi)
5. [Keunggulan Utama Tiap Cloud & Kapan Memilihnya](#5-keunggulan-utama-tiap-cloud--kapan-memilihnya)
6. [Checklist 10 Config/Setting Wajib Sebelum Go-Live (Semua Cloud)](#6-checklist-10-configsetting-wajib-sebelum-go-live-semua-cloud)
7. [Advanced Networking, Load Balancer (LB), & WAF — Detail Config & Setting Produksi](#7-advanced-networking-load-balancer-lb--waf--detail-config--setting-produksi)

---

## 1. Matriks Pemetaan Layanan Lengkap (AWS vs GCP vs Azure vs OCI)

### 1.1. Compute & Containers

| Kategori / Fungsi | AWS | GCP | Azure | OCI (Oracle Cloud) |
| :--- | :--- | :--- | :--- | :--- |
| **Virtual Machine (IaaS)** | Amazon EC2 | Compute Engine (GCE) | Azure Virtual Machines | OCI Compute Instances (VM & Bare Metal) |
| **Auto Scaling VM** | EC2 Auto Scaling | Managed Instance Groups (MIG) | Virtual Machine Scale Sets (VMSS) | Instance Pools & Autoscaling |
| **Managed Kubernetes** | Amazon EKS | Google Kubernetes Engine (GKE) | Azure Kubernetes Service (AKS) | Container Engine for Kubernetes (OKE) |
| **Serverless Containers** | AWS Fargate / App Runner | Cloud Run | Azure Container Apps (ACA) | OCI Container Instances |
| **Serverless Functions (FaaS)** | AWS Lambda | Cloud Run Functions | Azure Functions | OCI Functions (Fn Project) |
| **Container Registry** | Amazon ECR | Artifact Registry | Azure Container Registry (ACR) | OCI Registry (OCIR) |

### 1.2. Networking & Edge

| Kategori / Fungsi | AWS | GCP | Azure | OCI |
| :--- | :--- | :--- | :--- | :--- |
| **Virtual Private Network** | Amazon VPC | VPC Network *(Global!)* | Virtual Network (VNet) | Virtual Cloud Network (VCN) |
| **Firewall Level Instance/Subnet** | Security Groups & NACLs | VPC Firewall Rules | Network Security Groups (NSG) | Security Lists & Network Security Groups (NSG) |
| **Load Balancer (L4/L7)** | ALB (L7) & NLB (L4) | Cloud Load Balancing *(Global Anycast)* | App Gateway (L7) & Azure LB (L4) | OCI Load Balancer (L7) & Network LB (L4) |
| **Outbound Internet Private VM** | NAT Gateway | Cloud NAT | Azure NAT Gateway | NAT Gateway |
| **Managed DNS** | Amazon Route 53 | Cloud DNS | Azure DNS | OCI DNS |
| **CDN (Content Delivery)** | Amazon CloudFront | Cloud CDN | Azure Front Door | OCI CDN (via Akamai/Cloudflare/WAF) |
| **Web Application Firewall** | AWS WAF | Cloud Armor | Azure WAF | OCI Web Application Firewall (WAF) |
| **Private Connectivity ke SaaS/PaaS** | AWS PrivateLink / VPC Endpoints | Private Service Connect | Azure Private Link / Endpoints | Service Gateway & Private Endpoints |
| **Koneksi Dedicated On-Prem** | AWS Direct Connect | Cloud Interconnect | Azure ExpressRoute | OCI FastConnect |

### 1.3. Storage

| Kategori / Fungsi | AWS | GCP | Azure | OCI |
| :--- | :--- | :--- | :--- | :--- |
| **Object Storage** | Amazon S3 | Cloud Storage (GCS) | Azure Blob Storage | OCI Object Storage |
| **Block Storage (Disk VM)** | Amazon EBS (`gp3`/`io2`) | Persistent Disk / Hyperdisk | Azure Managed Disks | OCI Block Volumes |
| **Shared File Storage (NFS/SMB)** | Amazon EFS / FSx | Filestore | Azure Files / NetApp Files | OCI File Storage |
| **Cold / Archive Storage** | S3 Glacier / Deep Archive | GCS Coldline / Archive | Blob Cool / Cold / Archive | OCI Archive Storage |

### 1.4. Database, Cache, & Analytics

| Kategori / Fungsi | AWS | GCP | Azure | OCI |
| :--- | :--- | :--- | :--- | :--- |
| **Managed Relational DB** | Amazon RDS & Aurora | Cloud SQL & AlloyDB | Azure SQL & Flexible Server (PG/MySQL) | OCI Autonomous DB / Base DB / MySQL HeatWave |
| **Global / NoSQL Database** | DynamoDB / DocumentDB | Firestore / Bigtable / Spanner | Azure Cosmos DB | OCI NoSQL Database |
| **In-Memory Cache (Redis/Valkey)** | Amazon ElastiCache | Memorystore | Azure Cache for Redis | OCI Cache (Redis) |
| **Data Warehouse** | Amazon Redshift | BigQuery | Microsoft Fabric / Synapse | Autonomous Data Warehouse (ADW) |

### 1.5. Identity, Security, Governance, Messaging & Observability

| Kategori / Fungsi | AWS | GCP | Azure | OCI |
| :--- | :--- | :--- | :--- | :--- |
| **Identity & Access (IAM/RBAC)** | AWS IAM & IAM Identity Center | Cloud IAM | Microsoft Entra ID & Azure RBAC | OCI IAM (Domains, Policies, Compartments) |
| **Key Management (Enkripsi)** | AWS KMS | Cloud KMS | Azure Key Vault (Keys) | OCI Vault (KMS) |
| **Secret Management** | AWS Secrets Manager / SSM | Secret Manager | Azure Key Vault (Secrets) | OCI Vault (Secrets) |
| **Audit Logging (Siapa ubah apa)** | AWS CloudTrail | Cloud Audit Logs | Azure Activity Log | OCI Audit |
| **Security Posture (CSPM)** | Security Hub & GuardDuty | Security Command Center | Microsoft Defender for Cloud | OCI Cloud Guard |
| **Queue & Pub/Sub Messaging** | Amazon SQS & SNS | Cloud Tasks & Pub/Sub | Azure Queue & Service Bus / Event Grid | OCI Queue & Notifications / Streaming |
| **API Gateway** | Amazon API Gateway | Apigee / API Gateway | Azure API Management (APIM) | OCI API Gateway |
| **Monitoring & Log Aggregation** | Amazon CloudWatch | Cloud Monitoring & Logging | Azure Monitor & Log Analytics | OCI Monitoring & Logging |

---

## 2. Detail per Kategori: Fungsi, Config/Setting Wajib, & Use Case

### 2.1. Compute & Kubernetes (VM, EKS/GKE/AKS/OKE, Serverless)

- **Fungsi**: Menjalankan workload komputasi — mulai dari VM tradisional (*lift-and-shift*), container orkestrasi di Kubernetes, hingga *serverless* yang otomatis scale-to-zero.
- **Config / Setting Produksi Wajib**:
  - **Private Compute Only**: Jangan berikan Public IP langsung ke VM aplikasi atau Worker Node K8s; akses masuk lewat Load Balancer, akses admin lewat **SSM Session Manager** (AWS), **IAP** (GCP), **Azure Bastion**, atau **OCI Bastion**.
  - **Hardening VM**: Wajibkan **IMDSv2** (AWS), **Shielded VM** (GCP), matikan password SSH (SSH Key only), aktifkan enkripsi disk root.
  - **Keyless Workload Identity**: Pasang **IAM Instance Profile / IRSA** (AWS), **Workload Identity** (GCP/Azure AKS), atau **Instance/Workload Principal** (OCI) — nol API key di dalam VM/Pod.
  - **Autoscaling & Right-Sizing**: Gunakan HPA + Cluster Autoscaler (atau Karpenter di AWS / GKE Autopilot), dan manfaatkan **Spot / Preemptible VMs** (hemat 60–80%) untuk workload *stateless/batch* non-kritis.
- **Use Case**:
  - *Microservices produksi HA* → **EKS / GKE / AKS / OKE**
  - *API ringan / webhook / traffic fluktuatif* → **Cloud Run / Azure Container Apps / AWS Lambda**
  - *Aplikasi legacy / database self-managed* → **EC2 / GCE / Azure VM / OCI Bare Metal**

---

### 2.2. Networking & Edge (VPC/VNet/VCN, LB, WAF, Private Connectivity)

- **Fungsi**: Mengisolasi jaringan privat di cloud, mengatur lalu lintas masuk/keluar, terminasi HTTPS/TLS, serta menyaring serangan DDoS & OWASP Top 10 di *edge*.
- **Config / Setting Produksi Wajib**:
  - **Desain CIDR Non-Overlapping**: Bedakan blok CIDR antar environment dan antar cloud sejak hari pertama (misal `dev: 10.10.0.0/16`, `staging: 10.20.0.0/16`, `prod: 10.30.0.0/16`) agar mudah di-peering/VPN di masa depan.
  - **Segmentasi 3-Tier Subnet Multi-AZ**:
    - *Public Subnet*: Hanya untuk Load Balancer & NAT Gateway.
    - *Private App Subnet*: Untuk VM/Kubernetes Worker Nodes.
    - *Isolated Data Subnet*: Untuk Database & Cache (tanpa rute ke internet!).
  - **Default Deny Inbound**: Firewall/SG/NSG hanya membuka port yang benar-benar diperlukan dari sumber spesifik (hindari `0.0.0.0/0` pada port `22`, `3389`, `3306`, `5432`, `6379`).
  - **TLS 1.2 / 1.3 + WAF**: Paksa redirect HTTP → HTTPS di Load Balancer/CDN dan pasang **WAF** dengan managed rules (OWASP, Bot Control, Rate Limiting).
  - **Private Endpoints & Flow Logs**: Akses Object Storage/DB melalui *PrivateLink/Service Gateway* (traffic tidak keluar ke internet publik & hemat biaya NAT!) serta aktifkan **VPC/VNet/VCN Flow Logs** untuk forensik jaringan.
- **Use Case**: Website publik bertraffic tinggi dengan proteksi DDoS/WAF, interkoneksi *hybrid cloud* ke kantor/data center on-premise via VPN/Direct Connect/FastConnect.

---

### 2.3. Storage (Object Storage, Block Storage, & File Storage)

- **Fungsi**: Menyimpan aset statis, backup, data lake, Terraform state, media pengguna (*Object Storage*), disk OS/DB (*Block Storage*), dan direktori berbagi POSIX/SMB (*File Storage*).
- **Config / Setting Produksi Wajib**:
  - **Block All Public Access**: Aktifkan di level akun & bucket secara default (buka konten publik hanya via **CDN / CloudFront / Signed URLs**).
  - **Enkripsi At-Rest & In-Transit**: Aktifkan SSE-AES256/KMS (atau CMEK untuk regulasi ketat) dan tolak akses HTTP non-TLS (`aws:SecureTransport = false`).
  - **Versioning & Lifecycle Tiering**: Aktifkan **Object Versioning** untuk file penting (backup, Terraform state), lalu pasang **Lifecycle Rules** otomatis (misal pindah ke Infrequent Access/Cold setelah 30 hari, Archive setelah 90 hari, hapus versi lama setelah 365 hari) untuk memangkas biaya storage hingga 70%.
  - **Object Lock (WORM / Immutability)**: Wajib untuk bucket backup & audit log agar tidak bisa dihapus/dienkripsi bahkan oleh penyerang **ransomware**!
- **Use Case**: Static website + CDN, Data Lake & ML training datasets, penyimpanan dokumen aplikasi, remote state IaC, dan backup *immutable*.

---

### 2.4. Database & Caching

- **Fungsi**: Menyimpan data transaksional (*OLTP*), data analitik (*OLAP*), serta mempercepat pembacaan data berulang (*In-Memory Cache*).
- **Config / Setting Produksi Wajib**:
  - **Nol Akses Publik**: Matikan `PubliclyAccessible` / Public IP pada seluruh database produksi; letakkan di *Isolated Data Subnet*.
  - **High Availability (Multi-AZ / Multi-AD)**: Wajib aktif di `prod` (sinkron replikasi standby antar Availability Zone dengan *automatic failover* < 60 detik).
  - **Automated Backups + PITR**: Aktifkan *Point-in-Time Recovery* (retensi minimal 7–35 hari), *cross-region backup copy* untuk Disaster Recovery, dan **Deletion Protection** agar DB tidak bisa terhapus tidak sengaja.
  - **Enkripsi & TLS**: Aktifkan enkripsi storage KMS dan paksa koneksi SSL/TLS (`rds.force_ssl = 1`).
  - **Connection Pooling**: Gunakan **RDS Proxy / PgBouncer** untuk workload serverless/microservices agar koneksi DB tidak habis (*connection exhaustion*).
- **Use Case**:
  - Transaksi finansial/e-commerce → **RDS PostgreSQL/Aurora / Cloud SQL / Azure Flexible Server / OCI Autonomous DB**
  - Session store, rate limiting, leaderboard → **ElastiCache / Memorystore / Azure Redis / OCI Cache**
  - IoT / katalog produk skala global → **DynamoDB / Firestore / Cosmos DB**

---

### 2.5. IAM, Security, & Secret Management

- **Fungsi**: Mengatur siapa boleh mengakses resource apa (*authentication & authorization*), mengelola kunci enkripsi, menyimpan password/API key secara terpusat, dan mengaudit setiap aktivitas API.
- **Config / Setting Produksi Wajib**:
  - **Principle of Least Privilege & Group/Role-Based**: Berikan izin ke **Group/Role**, bukan langsung ke user perorangan; hindari `*:*` di produksi.
  - **SSO + MFA Wajib**: Integrasikan dengan Identity Provider perusahaan (Entra ID / Okta / Google Workspace) dan wajibkan **MFA** untuk seluruh akun manusia.
  - **Nol Static Credentials**: Gunakan **OIDC / Workload Identity Federation** untuk GitHub Actions / GitLab CI, serta **Managed Identity / IAM Role** untuk VM & Pod.
  - **Secret Rotation**: Simpan password DB & API key di **Secrets Manager / Key Vault / OCI Vault** dengan rotasi otomatis (jangan di `.env` Git atau plain-text config).
  - **Audit Logging & CSPM**: Pastikan **CloudTrail / Cloud Audit Logs / Activity Log / OCI Audit** aktif di **semua region** dan dikirim ke akun Security terpisah yang *immutable*, didampingi **Security Hub / Defender / Cloud Guard** untuk deteksi anomali.
- **Use Case**: Kepatuhan standar ISO 27001 / PCI-DSS / SOC2 / OJK, isolasi akses antar tim DevOps, Developer, dan Auditor.

---

### 2.6. Observability & Messaging

- **Fungsi**:
  - **Observability**: Mengumpulkan *Metrics, Logs, Traces* (3 pilar observabilitas) serta mengirim alert proaktif saat SLA/SLO terancam.
  - **Messaging**: Memisahkan (*decouple*) layanan secara asinkron agar lonjakan traffic tidak menjatuhkan sistem backend.
- **Config / Setting Produksi Wajib**:
  - **Log Retention Policy**: Selalu atur masa simpan log (misal 30–90 hari di hot storage, lalu arsipkan ke Object Storage) — membiarkan log *Never Expire* adalah penyebab #1 tagihan cloud membengkak diam-diam!
  - **Budget & Cost Anomaly Alerts**: Pasang alert otomatis di 50%, 80%, dan 100% anggaran bulanan sejak hari pertama membuat akun cloud.
  - **Dead-Letter Queue (DLQ)**: Setiap Queue/PubSub wajib memiliki DLQ + retry policy agar pesan gagal (*poison pill*) tidak macet selamanya dan mudah diinvestigasi.
- **Use Case**: Antrean pemrosesan pembayaran/notifikasi email (*SQS/PubSub/Service Bus*), deteksi dini lonjakan *5xx error* dan *high latency* ke Slack/PagerDuty.

---

## 3. Konsep Hierarki Akun & Isolasi (Landing Zone) di 4 Cloud

Memahami batas isolasi (*blast radius* & billing) sangat penting sebelum membangun arsitektur enterprise:

| Level Hierarki | AWS | GCP | Azure | OCI |
| :--- | :--- | :--- | :--- | :--- |
| **Root Perusahaan** | AWS Organization | Organization | Microsoft Entra Tenant (Root MG) | Tenancy (Root Compartment) |
| **Pengelompokan Divisi/Env** | Organizational Units (OUs) | Folders | Management Groups | Nested Compartments |
| **Batas Isolasi Resource & Billing** | **AWS Accounts** (pisah akun Dev, Prod, Security, Network!) | **Projects** (pisah project Dev, Prod, Shared VPC) | **Subscriptions** → **Resource Groups** | **Compartments** (bisa bersarang hingga 6 level) |
| **Guardrail Kebijakan Global** | Service Control Policies (SCP) | Organization Policies | Azure Policy | IAM Policies & Security Zones |

---

## 4. 4 Blueprint Use Case Arsitektur Produksi

### Blueprint 1: Web/API High-Availability 3-Tier (E-Commerce / Fintech / SaaS)
```text
Users ──► DNS + CDN + WAF ──► Load Balancer (Public Subnet, HTTPS TLS 1.3)
                                      │
                                      ▼
                     Managed K8s / Auto-Scaling VM (Private Subnet, Multi-AZ)
                            │                            │
                            ▼                            ▼
               Managed SQL Multi-AZ               Managed Redis Cache
               (Isolated Data Subnet)            (Isolated Data Subnet)
```
- **AWS**: Route 53 + CloudFront + WAF → ALB → EKS → Aurora PostgreSQL + ElastiCache + S3 + Secrets Manager.
- **GCP**: Cloud DNS + Cloud CDN + Cloud Armor → Global HTTP(S) LB → GKE → Cloud SQL HA + Memorystore + GCS.
- **Azure**: Azure DNS + Front Door (WAF) → AKS → Azure Database for PostgreSQL Flexible (Zone-Redundant) + Azure Redis + Blob Storage + Key Vault.
- **OCI**: OCI DNS + WAF → OCI Load Balancer → OKE → Autonomous DB / MySQL HeatWave + OCI Cache + Object Storage + Vault.

### Blueprint 2: Event-Driven / Serverless Order Processing
```text
Client ──► API Gateway ──► Function / Serverless Container ──► Message Queue / PubSub ──► Worker Function ──► NoSQL DB + Object Storage
```
- Cocok untuk lonjakan traffic tinggi (flash sale, pemrosesan dokumen/gambar, webhook pembayaran) dengan biaya bayar-sesuai-pakai (*pay-per-use*).

### Blueprint 3: Enterprise Multi-Environment Landing Zone
- Memisahkan akun/project **Management/Billing**, **Security/Audit** (tempat semua log CloudTrail/Audit dikirim secara *immutable*), **Shared Network** (Transit Gateway / Hub VNet / DRG), **Non-Prod (Dev/Staging)**, dan **Production** dengan guardrail SCP/Org Policy/Azure Policy.

### Blueprint 4: Multi-Cloud / Hybrid Data & AI Platform
- Aplikasi utama berjalan di AWS/Azure, tetapi analitik data memanfaatkan **GCP BigQuery / Vertex AI**, atau beban kerja database Oracle/GPU berat memanfaatkan **OCI** (karena biaya egress rendah & performa Bare Metal) dihubungkan lewat **Azure Interconnect for OCI / FastConnect / VPN**.

---

## 5. Keunggulan Utama Tiap Cloud & Kapan Memilihnya

| Cloud | Keunggulan Utama | Paling Cocok Untuk |
| :--- | :--- | :--- |
| **AWS** | Layanan paling lengkap (200+ services), ekosistem komunitas/IaC paling matang, jangkauan global terbesar (termasuk Region Jakarta `ap-southeast-3` & Singapore `ap-southeast-1`). | Startup hingga enterprise yang butuh katalog layanan luas, fleksibilitas tinggi, dan talenta DevOps paling mudah dicari. |
| **GCP** | Jaringan global superior (*Global VPC & Anycast LB*), **GKE** terbaik di kelasnya, **BigQuery** & AI/ML (Vertex AI) sangat kuat, **Cloud Run** super praktis. | Tim *cloud-native* Kubernetes, Data Engineering/Analytics skala besar, dan AI/ML. |
| **Azure** | Integrasi tak tertandingi dengan ekosistem Microsoft (**Entra ID / AD**, Microsoft 365, Windows Server, .NET, SQL Server, GitHub), dukungan **Hybrid Cloud** (Azure Arc) sangat kuat. | Enterprise korporat yang sudah berbasis Microsoft/Active Directory dan arsitektur hybrid. |
| **OCI** | **Harga sangat kompetitif** (bandwidth egress jauh lebih murah — 10 TB/bulan gratis!), **Always Free Tier** paling dermawan (ARM Ampere 4 OCPU + 24 GB RAM!), performa **Bare Metal** & **Oracle Autonomous DB** terbaik. | Beban kerja database Oracle, workload dengan egress traffic besar, HPC/GPU, serta efisiensi biaya infrastruktur. |

---

## 6. Checklist 10 Config/Setting Wajib Sebelum Go-Live (Semua Cloud)

- [ ] **MFA & SSO aktif** pada seluruh akun user/root; nol pemakaian akun Root untuk operasional harian.
- [ ] **Budget & Billing Alerts** sudah terpasang (50%, 80%, 100% + anomaly detection).
- [ ] **Seluruh VM, Kubernetes Nodes, & Database berada di Private Subnet** (nol Public IP langsung ke DB/App).
- [ ] **Firewall / SG / NSG menerapkan *Least Privilege*** (nol `0.0.0.0/0` pada port SSH/RDP/Database).
- [ ] **Object Storage memblokir seluruh akses publik**, terenkripsi, dan memiliki Lifecycle Rules.
- [ ] **Enkripsi aktif** baik *in-transit* (TLS 1.2/1.3) maupun *at-rest* (KMS/CMEK) pada disk, storage, dan DB.
- [ ] **Database produksi Multi-AZ HA**, automated backup + PITR aktif, dan **Deletion Protection** menyala.
- [ ] **Audit Logs (CloudTrail / Cloud Audit / Activity Log / OCI Audit)** aktif di semua region & retensi log terkonfigurasi.
- [ ] **Keyless Auth (OIDC / Managed Identity / IAM Role)** dipakai di CI/CD dan aplikasi (nol static API key).
- [ ] **Tagging / Labeling Standar** (`Environment`, `Owner`, `Project`, `CostCenter`, `ManagedBy`) diterapkan untuk pelacakan biaya (*FinOps*) dan tata kelola.


---

## 7. Advanced Networking, Load Balancer (LB), & WAF — Detail Config & Setting Produksi

Bagian ini membahas konfigurasi tingkat lanjut (*production tuning*) untuk **Cloud Networking**, **Load Balancer (L4/L7)**, dan **WAF + DDoS Protection** di **AWS, GCP, Azure, dan OCI** agar arsitektur tahan serangan, bebas *502/504*, dan siap skala enterprise.

---

### 7.1. Advanced Cloud Networking (Hub-and-Spoke, Hybrid BGP, Private DNS & Endpoints)

#### A. Topologi Hub-and-Spoke dengan Centralized Inspection & Egress
Alih-alih menghubungkan semua VPC/VNet satu sama lain secara *full-mesh* (rumit saat > 5 VPC), enterprise menggunakan pola **Hub-and-Spoke**:

```text
                      +-----------------------------------------------+
                      |              HUB / INSPECTION VPC             |
 On-Premise DC <====> |  Transit Router (TGW / vWAN / NCC / DRG v2)   | <===> Internet
 (Direct Connect /    |  + Centralized Firewall (L7 Inspection + IDS) |       (Centralized NAT)
  ExpressRoute / BGP) |  + Shared Private DNS Resolver                |
                      +-------+---------------+---------------+-------+
                              |               |               |
                              v               v               v
                       [ Spoke: Dev ]  [ Spoke: Prod ]  [ Spoke: Data ]
                       (10.10.0.0/16)  (10.20.0.0/16)   (10.30.0.0/16)
```

| Komponen Advanced Network | AWS | GCP | Azure | OCI |
| :--- | :--- | :--- | :--- | :--- |
| **Central Transit Hub** | AWS Transit Gateway (TGW) | Network Connectivity Center (NCC) / Shared VPC | Azure Virtual WAN (vWAN) / Hub VNet | Dynamic Routing Gateway v2 (DRG) |
| **Centralized Firewall (East-West & Egress)** | AWS Network Firewall / Gateway Load Balancer (GWLB) | Cloud NGFW Enterprise (IDS/IPS) | Azure Firewall Premium (IDPS + TLS Inspection) | OCI Network Firewall (Palo Alto engine) |
| **Private DNS Hybrid (Split-Horizon)** | Route 53 Private Hosted Zone + Resolver Inbound/Outbound Endpoints | Cloud DNS Private Zones + Forwarding / Peering | Azure Private DNS Zones + Private DNS Resolver | OCI Private DNS Views + Listener/Forwarder |
| **Akses Layanan Cloud Tanpa NAT** | S3/DynamoDB **Gateway Endpoint** (gratis!) & **Interface Endpoint** (PrivateLink) | Private Google Access & Private Service Connect (PSC) | Azure Private Endpoints & Service Endpoints | **Service Gateway** (gratis!) & Private Endpoints |

#### B. Setting Wajib Advanced Networking
1. **Appliance Mode / Symmetric Routing**: Saat mengirim traffic antar-Spoke melewati Firewall terpusat (misal AWS TGW + Network Firewall), **wajib aktifkan `Appliance Mode`** agar paket pergi dan pulang melewati AZ & instance firewall yang sama (mencegah *asymmetric routing drop* oleh stateful firewall!).
2. **Redundansi Hybrid BGP (Active-Active)**: Untuk VPN IPSec / Direct Connect / ExpressRoute / FastConnect, selalu gunakan **minimal 2 tunnel/circuit di 2 lokasi/AZ berbeda** dengan **dynamic routing BGP** (aktifkan **BFD — Bidirectional Forwarding Detection** agar failover terjadi dalam hitungan detik, bukan 90 detik default BGP hold timer).
3. **Hemat Biaya NAT Gateway**: Pasang **Gateway Endpoint** (AWS S3/DynamoDB) atau **Service Gateway** (OCI Object Storage) agar traffic pull image/backup tidak terkena biaya *data processing per GB* di NAT Gateway.
4. **Cegah DNS Exfiltration**: Aktifkan **DNS Firewall** (Route 53 Resolver DNS Firewall / Azure Firewall DNS Proxy / Cloud NGFW) untuk memblokir domain malware/C2 dari dalam private subnet.

---

### 7.2. Advanced Load Balancer (L4 vs L7) — Config & Tuning Produksi

#### A. Pemilihan Layer 7 (HTTP/HTTPS) vs Layer 4 (TCP/UDP)

| Aspek | Layer 7 Load Balancer (ALB / Cloud HTTP(S) LB / App Gateway / OCI L7 LB) | Layer 4 Load Balancer (NLB / Passthrough NLB / Azure LB / OCI NLB) |
| :--- | :--- | :--- |
| **Kemampuan Routing** | Host-based (`api.site.com`), Path-based (`/v2/*`), Header/Cookie routing, Weighted Canary | Hanya berdasarkan IP + Port (TCP/UDP/TLS passthrough) |
| **TLS Termination & WAF** | Ya (native TLS offload, mTLS, integrasi WAF L7) | Umumnya passthrough ke backend (atau TLS offload tanpa inspeksi HTTP) |
| **Latency & Static IP** | Sangat baik untuk web/API; IP bisa dinamis (berbasis DNS) | Ultra-low latency, jutaan RPS, **Static IP per AZ** (cocok untuk IP whitelisting B2B & non-HTTP seperti gRPC/MQTT/DB) |

#### B. 7 Setting Kritis Load Balancer (Anti-502, Anti-Downtime, & Aman)

1. **TLS Security Policy Modern**:
   - Paksa **TLS 1.2 minimal + TLS 1.3** (matikan TLS 1.0/1.1 & cipher lemah CBC/RC4):
     - **AWS ALB**: `ELBSecurityPolicy-TLS13-1-2-2021-06`
     - **GCP LB**: SSL Policy Profile `MODERN` atau `RESTRICTED` (`TLS_1_2`)
     - **Azure App Gateway**: `AppGwSslPolicy20220101S`
     - **OCI LB**: `oci-modern-ssl-cipher-suite-v1`
   - Selalu pasang Listener Port `80` dengan action **Permanent Redirect (`301`) ke HTTPS Port `443`**.
   - Untuk API B2B / perbankan (*zero-trust*), aktifkan **mTLS (Mutual TLS)** di L7 LB dengan Trust Store CA internal.
2. **Aturan Emas Keep-Alive Timeout (Solusi Utama Error `502 Bad Gateway` Acak!)**:
   - **WAJIB**: `Backend Server Keep-Alive Timeout` **HARUS LEBIH BESAR** dari `Load Balancer Idle Timeout`!
   - *Contoh*: Jika AWS ALB Idle Timeout = **`60 detik`**, set Keep-Alive di backend (Nginx `keepalive_timeout 65s;`, Node.js `server.keepAliveTimeout = 65000; server.headersTimeout = 66000;`). Jika backend menutup koneksi duluan di detik ke-5 sementara LB mengirim request pada koneksi tersebut → muncul error **502 Bad Gateway**!
3. **Health Check yang Tepat**:
   - Arahkan ke endpoint khusus ringan (`/healthz` atau `/ready`) yang mengembalikan HTTP `200`. **Jangan** melakukan query berat ke database eksternal pada Liveness/LB health check (jika DB lambat sesaat, LB akan mencabut *semua* backend dan memperparah *cascading outage*!).
   - Setting standar seimbang: `Interval = 10–15s`, `Timeout = 5s`, `Healthy threshold = 2`, `Unhealthy threshold = 3`.
4. **Connection Draining / Deregistration Delay**:
   - Set **`30–60 detik`** (default AWS sering 300 detik yang memperlambat deployment!).
   - Pastikan aplikasi menangani sinyal `SIGTERM` dengan *graceful shutdown* (di Kubernetes, tambahkan `lifecycle.preStop` sleep `5–10s` agar endpoint LB sempat menghapus IP Pod sebelum Pod berhenti menerima koneksi).
5. **Client IP Preservation**:
   - Di **L7 LB**: Backend membaca IP asli pengguna dari header **`X-Forwarded-For`** (ambil IP *kanan paling luar* yang dipercaya dari LB Anda, **jangan percaya mentah-mentah** nilai paling kiri karena mudah dipalsukan oleh klien!).
   - Di **L4 LB**: Aktifkan **Preserve Client IP** atau **Proxy Protocol v2** agar backend mengetahui IP sumber asli.
6. **HTTP/2 & gRPC + Invalid Header Dropping**:
   - Aktifkan **`drop_invalid_header_fields = true`** (AWS ALB) untuk mencegah serangan *HTTP Request Smuggling*.
   - Aktifkan **HTTP/2** (wajib untuk traffic gRPC) dan **Cross-Zone Load Balancing** agar distribusi traffic merata saat jumlah backend antar-AZ tidak seimbang.
7. **Access Logs & Deletion Protection**:
   - Aktifkan **Deletion Protection** di LB produksi dan kirim **Access Logs** ke S3/GCS/Log Analytics (sangat vital untuk membedakan apakah error 5xx berasal dari LB atau dari backend!).

#### C. Contoh Konfigurasi Production ALB + Target Group + TLS 1.3 (Terraform AWS)
```hcl
resource "aws_lb" "app" {
  name                       = "prod-app-alb"
  load_balancer_type         = "application"
  subnets                    = module.network.public_subnet_ids
  security_groups            = [aws_security_group.alb.id]
  enable_deletion_protection = true
  drop_invalid_header_fields = true  # Cegah HTTP Request Smuggling!
  idle_timeout               = 60    # Pastikan backend keep-alive > 60s (misal 65s)

  access_logs {
    bucket  = aws_s3_bucket.lb_logs.id
    prefix  = "prod-alb"
    enabled = true
  }
}

resource "aws_lb_target_group" "app" {
  name                 = "prod-app-tg"
  port                 = 8080
  protocol             = "HTTP"
  target_type          = "ip"        # Wajib "ip" untuk EKS / Fargate
  vpc_id               = module.network.vpc_id
  deregistration_delay = 30          # Connection draining 30 detik (sinkron dengan graceful shutdown)

  health_check {
    path                = "/healthz"
    interval            = 15
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
    matcher             = "200"
  }
}

resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.app.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = var.acm_certificate_arn

  # Default action: tolak traffic langsung yang TIDAK melewati CDN/WAF (Origin Protection!)
  default_action {
    type = "fixed-response"
    fixed_response {
      content_type = "text/plain"
      message_body = "Forbidden"
      status_code  = "403"
    }
  }
}

# Hanya teruskan traffic yang membawa secret header resmi dari CloudFront/WAF
resource "aws_lb_listener_rule" "allow_cdn_only" {
  listener_arn = aws_lb_listener.https.arn
  priority     = 10

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }

  condition {
    http_header {
      http_header_name = "X-Origin-Verify"
      values           = [var.origin_verify_secret] # Simpan & rotasi di Secrets Manager!
    }
  }
}
```

---

### 7.3. Advanced WAF & DDoS Protection — Arsitektur, Rule Tuning, & Anti-Bypass

#### A. Arsitektur Pertahanan Berlapis (*Defense-in-Depth*) & Anti-Bypass WAF

```text
Internet ──► [ Layer 1: DDoS L3/L4 ] ──► [ Layer 2: CDN + WAF L7 ] ──(Tambah X-Origin-Verify)──► [ Origin LB ]
             (Shield / Cloud Armor       (OWASP CRS, Rate Limit,      + SG hanya izinkan          (Cek header
              / Azure DDoS / OCI)         Bot Control, Geo-Block)     Prefix List CDN!)            secret!)
```

> **Celah Keamanan Paling Umum (*WAF Bypass*)**: Banyak tim memasang WAF di CloudFront / Azure Front Door / Cloudflare, tetapi Security Group Origin ALB masih membuka `0.0.0.0/0:443`. Penyerang cukup mencari IP Origin lalu menembak langsung tanpa melewati WAF!
> **Solusi Wajib (2 Lapis)**:
> 1. **Network Lock**: Batasi Security Group / NSG Origin LB agar hanya menerima port `443` dari **Managed Prefix List CDN** (AWS `com.amazonaws.global.cloudfront.origin-facing`) atau **Service Tag** (`AzureFrontDoor.Backend`).
> 2. **Header Lock**: Suntikkan header rahasia (`X-Origin-Verify` yang dirotasi berkala) dari CDN/WAF, lalu tolak (`403`) seluruh request di Origin LB yang tidak memiliki header tersebut.

#### B. Proses Rollout Rule WAF yang Aman (Anti-Outage!)
**JANGAN PERNAH** langsung menyalakan rule WAF baru dalam mode `Block`/`Prevention` di produksi!
1. **Tahap 1 — Mode `Count` / `Detection` / `Preview` (7–14 hari)**: Semua traffic tetap lewat, tetapi setiap kecocokan rule tercatat di log WAF.
2. **Tahap 2 — Analisis *False Positive***: Cari endpoint sah yang terpicu (kasus klasik: upload file besar terkena rule `SizeRestrictions_BODY`, CMS/Rich-Text editor terkena rule `CrossSiteScripting_BODY`, atau GraphQL terkena rule SQLi).
3. **Tahap 3 — Tambah *Scoped Exclusion***: Jangan mematikan rule SQLi/XSS secara global! Kecualikan hanya pada path & field spesifik (misal `URI == /api/v1/articles` dan hanya pada JSON key `body.html_content`).
4. **Tahap 4 — Aktifkan Mode `Block` / `Prevention`**.

#### C. 6 Rule WAF Wajib di Produksi

| Jenis Rule | Konfigurasi & Rekomendasi Setting |
| :--- | :--- |
| **1. OWASP Core Rule Set (CRS)** | Aktifkan *Managed Rule Groups* untuk **Common/Core, Known Bad Inputs, SQLi, & Linux/Unix LFI** (AWS: `AWSManagedRulesCommonRuleSet`, `AWSManagedRulesSQLiRuleSet`; GCP Cloud Armor: `evaluatePreconfiguredWaf('sqli-v33-stable')`; Azure WAF: **DRS 2.1**; OCI WAF: OWASP Protection Rules). |
| **2. Rate-Based Rules (Rate Limiting)** | Pasang batas berlapis berdasarkan endpoint sensitif:<br>• Endpoint kritis (`/login`, `/register`, `/otp`, `/forgot-password`): ketat, misal **`100 req / 5 menit`** per IP (action: **Challenge/CAPTCHA** atau **Block**).<br>• Endpoint API/web umum: misal **`2.000 req / 5 menit`** per IP. |
| **3. IP Reputation & Threat Intel** | Aktifkan `AWSManagedRulesAmazonIpReputationList` / `AnonymousIpList` (memblokir botnet, Tor exit nodes, dan IP penyerang yang dikenal global). |
| **4. Bot Control / JS Challenge** | Gunakan **Challenge / CAPTCHA** untuk bot scraper & credential stuffing pada halaman login/checkout (jauh lebih ramah UX daripada langsung blokir IP kantor/NAT bersama!). |
| **5. Geo-Blocking** | Jika bisnis Anda khusus Indonesia/Asia Tenggara, blokir atau berikan Challenge pada traffic dari negara non-target (kecuali webhook partner global seperti Stripe/GitHub). |
| **6. WAF Logging + Secret Redaction** | Aktifkan full logging ke S3/SIEM, **WAJIB aktifkan `redacted_fields`** untuk menyensor header **`Authorization`**, **`Cookie`**, dan **`X-Api-Key`** agar JWT/session user tidak tersimpan plain-text di log WAF! |

#### D. Contoh Konfigurasi Production AWS WAF v2 (Terraform)
```hcl
resource "aws_wafv2_web_acl" "prod" {
  name  = "prod-web-acl"
  scope = "REGIONAL" # Gunakan "CLOUDFRONT" (di region us-east-1) jika dipasang di CloudFront

  default_action {
    allow {}
  }

  # Priority 1: Blokir IP berbahaya (Threat Intelligence AWS)
  rule {
    name     = "AWSManagedIpReputation"
    priority = 1
    override_action { none {} } # Ikuti action default rule group (Block)

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesAmazonIpReputationList"
        vendor_name = "AWS"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "IpReputation"
      sampled_requests_enabled   = true
    }
  }

  # Priority 2: Rate Limiting ketat khusus endpoint /login & /otp (anti brute-force!)
  rule {
    name     = "RateLimitAuthEndpoints"
    priority = 2
    action { block {} }

    statement {
      rate_based_statement {
        limit              = 100 # Maks 100 request per 5 menit per IP
        aggregate_key_type = "IP"

        scope_down_statement {
          byte_match_statement {
            search_string         = "/api/v1/auth/"
            positional_constraint = "STARTS_WITH"
            field_to_match { uri_path {} }
            text_transformation {
              priority = 0
              type     = "LOWERCASE"
            }
          }
        }
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "RateLimitAuth"
      sampled_requests_enabled   = true
    }
  }

  # Priority 3: OWASP Common Rules (contoh override 1 sub-rule ke Count jika ada upload besar)
  rule {
    name     = "AWSManagedCommonRules"
    priority = 3
    override_action { none {} }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesCommonRuleSet"
        vendor_name = "AWS"

        rule_action_override {
          name = "SizeRestrictions_BODY"
          action_to_use { count {} } # Ubah ke Count khusus rule body > 8KB jika ada fitur upload
        }
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "CommonRules"
      sampled_requests_enabled   = true
    }
  }

  # Priority 4: OWASP SQL Injection Protection
  rule {
    name     = "AWSManagedSQLiRules"
    priority = 4
    override_action { none {} }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesSQLiRuleSet"
        vendor_name = "AWS"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "SQLiRules"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "ProdWebACL"
    sampled_requests_enabled   = true
  }
}

# WAF Logging dengan Redaction pada Authorization & Cookie (WAJIB untuk privasi!)
resource "aws_wafv2_web_acl_logging_configuration" "prod" {
  log_destination_configs = [aws_s3_bucket.waf_logs.arn] # Nama bucket wajib diawali `aws-waf-logs-`
  resource_arn            = aws_wafv2_web_acl.prod.arn

  redacted_fields {
    single_header { name = "authorization" }
  }
  redacted_fields {
    single_header { name = "cookie" }
  }
}
```

---

### 7.4. Ringkasan Pemetaan Config WAF & DDoS di 4 Cloud

| Fitur Keamanan Edge | AWS | GCP | Azure | OCI |
| :--- | :--- | :--- | :--- | :--- |
| **WAF Engine** | AWS WAF v2 (ALB / CloudFront / API GW) | Google Cloud Armor (Global LB) | Azure WAF Policy (Front Door / App GW) | OCI WAF (Edge / Regional LB) |
| **Managed Rule Set** | AWS Managed Rules (Core, SQLi, Bot, IP Rep) | Preconfigured WAF Rules (ModSecurity CRS 3.3) | Default Rule Set (**DRS 2.1**) & Bot Manager | OCI Protection Capabilities (OWASP CRS) |
| **Test Mode (Anti-Outage)** | Action `Count` | `preview = true` | Policy Mode `Detection` | Action `CHECK` (log only) |
| **DDoS Protection** | Shield Standard (gratis) / Shield Advanced (L7 + DRT) | Cloud Armor Standard / Enterprise (Adaptive Protection ML) | Azure DDoS Network Protection | OCI DDoS Protection (Always-On L3/L4) |
| **Origin Lock Mechanism** | CloudFront Prefix List + Custom Header `X-Origin-Verify` | Private Origin + IAP / Custom Header + Cloud Armor | Service Tag `AzureFrontDoor.Backend` + `X-Azure-FDID` Header | NSG/Security List + WAF Access Control Rules |
