# Arsitektur & Topologi Keamanan Kubernetes (K8s): FE, BE, QA, Redis, Queue, & DB/RDS (Zero-Trust Design & Use Cases)

Panduan desain **Arsitektur & Topologi Keamanan Kubernetes Production-Grade** yang memisahkan dan mengamankan seluruh lapisan aplikasi — mulai dari **Edge/WAF**, **Frontend (FE)**, **Backend (BE)**, lingkungan **QA/Staging**, **Cache (Redis)**, **Message Broker (Kafka/RabbitMQ)**, hingga **Database (RDS/Managed SQL)** — lengkap dengan diagram topologi, matriks firewall *Zero-Trust*, manifest `NetworkPolicy` & RBAC siap pakai, serta simulasi skenario serangan nyata.

---

## Daftar Isi

1. [Desain Topologi Arsitektur End-to-End (Mermaid & ASCII)](#1-desain-topologi-arsitektur-end-to-end-mermaid--ascii)
2. [Matriks Komunikasi Zero-Trust (Siapa Boleh Akses Siapa)](#2-matriks-komunikasi-zero-trust-siapa-boleh-akses-siapa)
3. [Desain Isolasi Environment: Production vs QA / Staging](#3-desain-isolasi-environment-production-vs-qa--staging)
4. [Desain Keamanan Tiap Komponen (FE, BE, QA, Redis, Queue, RDS)](#4-desain-keamanan-tiap-komponen-fe-be-qa-redis-queue-rds)
5. [Implementasi Manifest Keamanan K8s (`NetworkPolicy`, RBAC, ExternalSecret)](#5-implementasi-manifest-keamanan-k8s-networkpolicy-rbac-externalsecret)
6. [3 Use Case Nyata (Skenario Serangan, QA Automation, & DB Migration)](#6-3-use-case-nyata-skenario-serangan-qa-automation--db-migration)
7. [Checklist Audit Keamanan Topologi K8s](#7-checklist-audit-keamanan-topologi-k8s)

---

## 1. Desain Topologi Arsitektur End-to-End (Mermaid & ASCII)

### 1.1. Diagram Topologi (Mermaid)

```mermaid
flowchart TB
    subgraph EXT["Internet & Corporate Access"]
        USER["End Users (Browser / Mobile)"]
        QA_USER["QA & Dev Team (Office / Corporate VPN / SSO)"]
    end

    subgraph EDGE["Edge Security Layer"]
        WAF["CDN + WAF (OWASP CRS, Rate Limit, Bot Control, DDoS)"]
    end

    subgraph VPC_PROD["Production VPC / VNet (Multi-AZ)"]
        subgraph PUB_SUB["Public / DMZ Subnets"]
            ALB["L7 Load Balancer (TLS 1.3 + X-Origin-Verify)"]
            NAT["NAT Gateway (Controlled Egress)"]
        end

        subgraph K8S_PROD["Private Subnets: Production K8s Cluster (Private API Endpoint)"]
            ING["Ingress Controller / Gateway API (Namespace: ingress-system)"]
            subgraph NS_FE["Namespace: fe-prod (Node Pool FE)"]
                FE["Frontend Pods (Next.js / React / Nginx)\nNon-Root | ReadOnlyFS"]
            end
            subgraph NS_BE["Namespace: be-prod (Node Pool BE)"]
                BE["Backend API Pods (Go / Java / Node)\nmTLS | IRSA/Workload Identity"]
                WORKER["Async Worker & DB Migrator Job"]
            end
            subgraph NS_SEC["Namespace: security & observability"]
                ESO["External Secrets Operator"]
                KYV["Kyverno / OPA + Falco (eBPF)"]
            end
        end

        subgraph DATA_SUB["Isolated Data Subnets (NO Internet Route!)"]
            REDIS["Managed Redis / Valkey\nPort 6379 | TLS + ACL | Multi-AZ"]
            MQ["Message Queue (Kafka / RabbitMQ / SQS)\nTLS + SASL"]
            RDS["Managed DB / RDS PostgreSQL\nPort 5432 | Multi-AZ | Force TLS | KMS"]
        end
    end

    subgraph VPC_NONPROD["Non-Prod VPC / Account (Terisolasi Penuh dari Prod!)"]
        ALB_QA["Internal LB (VPN / IP Whitelist Only)"]
        subgraph K8S_QA["QA / Staging K8s Cluster (Namespace: qa)"]
            FE_QA["FE QA Pods"]
            BE_QA["BE QA Pods"]
        end
        DATA_QA["QA Redis + QA RDS (Masked / Synthetic Data Only!)"]
    end

    SM["Cloud Secrets Manager / KMS / Vault"]

    USER -->|"HTTPS 443"| WAF
    WAF -->|"HTTPS 443 + Secret Header"| ALB
    ALB --> ING
    ING -->|"HTTP/mTLS (/*)"| FE
    ING -->|"HTTP/mTLS (/api/*)"| BE
    FE -->|"mTLS 8080 (API Call Only)"| BE
    BE -->|"TLS 6379"| REDIS
    BE -->|"TLS 9092/5671"| MQ
    BE -->|"TLS 5432 (DML Only)"| RDS
    WORKER -->|"TLS 5432 (DDL/Job)"| RDS
    WORKER -->|"TLS"| MQ
    ESO -->|"Private Endpoint (IRSA)"| SM
    BE -.->|"Egress via NAT"| NAT

    QA_USER -->|"VPN + SSO (443)"| ALB_QA
    ALB_QA --> FE_QA
    ALB_QA --> BE_QA
    FE_QA --> BE_QA
    BE_QA --> DATA_QA
```

### 1.2. Diagram Topologi ASCII (Layer & Segmentasi Jaringan)

```text
[ End Users ] ──(443)──► [ CDN + WAF + DDoS ] ──(443 + X-Origin-Verify)──► [ L7 Load Balancer (Public Subnet) ]
                                                                                      │
=============================================== PRIVATE K8S SUBNETS (MULTI-AZ) =======▼========================
  ┌──────────────────────────────────────────────┐
  │ Ingress Controller (NS: ingress-system)      │  • Terminasi/Re-encrypt TLS + Rate Limit + Body Limit
  └───────────────┬──────────────────────┬───────┘
                  │ (/*)                 │ (/api/*)
                  ▼                      ▼
  ┌─────────────────────────┐   ┌───────────────────────────────┐
  │ NS: fe-prod             │   │ NS: be-prod                   │  • Default-Deny NetworkPolicy di SEMUA NS!
  │  [ FE Pods :3000 ] ─────┼──►│  [ BE API Pods :8080 ]        │  • mTLS antar Pod (Cilium / Istio)
  │  (DILARANG ke DB/Redis!)│   │  [ Worker & DB Migrator Job ] │  • PodSecurity: restricted + Kyverno + Falco
  └─────────────────────────┘   └───────┬──────────┬─────────┬──┘
                                        │ 6379 TLS │ 5671/   │ 5432 TLS
========================================▼==========▼=========▼======== ISOLATED DATA SUBNETS (NO INTERNET!) ===
                                 ┌────────────┐ ┌────────┐ ┌───────────────────────┐
                                 │ Redis/     │ │ Kafka/ │ │ RDS / Managed SQL     │
                                 │ Valkey HA  │ │ Rabbit │ │ (Multi-AZ, Force SSL, │
                                 │ (ACL+TLS)  │ │ (SASL) │ │  KMS, PgBouncer)      │
                                 └────────────┘ └────────┘ └───────────────────────┘

=============================================== ISOLASI TERPISAH: QA / STAGING ================================
[ QA / Dev via VPN + SSO ] ──► [ Internal LB ] ──► [ NS: qa (FE-QA -> BE-QA) ] ──► [ QA Redis + QA RDS ]
                                                   * NOL konektivitas & NOL kredensial ke Prod! *
                                                   * Data di QA RDS wajib Masked / Synthetic!   *
```

---

## 2. Matriks Komunikasi Zero-Trust (Siapa Boleh Akses Siapa)

Prinsip utamanya adalah **Default Deny All**: tidak ada satu pun komunikasi yang diizinkan kecuali ditulis eksplisit di **Kubernetes `NetworkPolicy`** DAN **Cloud Security Group / NSG**.

| Sumber (*Source*) | Tujuan (*Destination*) | Port & Protokol | Pengaman Wajib | Status |
| :--- | :--- | :--- | :--- | :--- |
| Internet (`0.0.0.0/0`) | CDN + WAF | `443/TCP` (HTTPS) | TLS 1.3, OWASP CRS, Rate Limit, Bot Control | **ALLOW** |
| Internet (`0.0.0.0/0`) | Origin LB / FE / BE / Redis / RDS langsung | Semua port | Prefix List CDN + `X-Origin-Verify` + Private Subnet | **DENY** |
| Ingress Controller | `fe-prod` (`/*`) & `be-prod` (`/api/*`) | `3000` / `8080` | Internal TLS / mTLS | **ALLOW** |
| **`fe-prod` (Frontend)** | **`be-prod` (Backend API)** | `8080/TCP` | mTLS + JWT/OAuth2 User Token | **ALLOW** |
| **`fe-prod` (Frontend)** | **Redis / Kafka / RDS** | `6379` / `9092` / `5432` | Diblokir oleh K8s `NetworkPolicy` & Cloud SG | **DENY TOTAL** |
| **`be-prod` (Backend API)** | **Redis / Valkey** | `6379/TCP` | TLS in-transit + Redis ACL/AUTH + SG BE only | **ALLOW** |
| **`be-prod` (Backend API)** | **Kafka / RabbitMQ** | `9092` / `5671` | TLS + SASL/SCRAM atau IAM Auth | **ALLOW** |
| **`be-prod` (Backend API)** | **RDS / Managed DB** | `5432` / `3306` | Force TLS + DB User **DML-Only** (`SELECT/INSERT/UPDATE/DELETE`) + PgBouncer | **ALLOW** |
| **`db-migrator` Job** | **RDS / Managed DB** | `5432` / `3306` | ServiceAccount & DB User khusus **DDL** (`ALTER/CREATE`) saat deploy saja | **ALLOW** |
| **QA (`qa` NS / Cluster)** | **Production (FE/BE/Redis/RDS/Secrets)** | Semua port | Akun/VPC/Cluster terpisah atau Default-Deny NS | **DENY TOTAL** |
| **QA Team (via VPN/SSO)** | **QA Internal LB (`qa.internal`)** | `443/TCP` | Corporate VPN / Zero-Trust IAP / IP Allowlist | **ALLOW** |
| **Admin / CI/CD** | **K8s API Server (`6443`)** | `6443/TCP` | Private API Endpoint (VPN/Bastion) + RBAC + OIDC (GitOps Pull via Argo CD) | **ALLOW (Restricted)** |

---

## 3. Desain Isolasi Environment: Production vs QA / Staging

### Pilihan A: Multi-Cluster + Multi-Account (**WAJIB untuk Enterprise / FSI / OJK**)
- **Cluster 1 (`k8s-prod`)** berada di **AWS Account / GCP Project / Azure Subscription Production** (akses manusia *read-only*, semua deploy lewat GitOps Argo CD/Flux).
- **Cluster 2 (`k8s-nonprod`)** berada di **Account/Project Non-Prod** yang menampung namespace `dev`, `qa`, dan `uat`.
- **Keuntungan**: *Blast radius* nol antara QA dan Prod; uji upgrade versi Kubernetes atau *load testing* berat di QA tidak akan pernah membuat Control Plane atau Worker Node Production melambat; audit kepatuhan jauh lebih mudah.

### Pilihan B: Single-Cluster Multi-Namespace (Hanya untuk Startup / Budget Sangat Terbatas)
Jika terpaksa berbagi 1 cluster, **wajib terapkan 5 pengaman keras ini**:
1. **Dedicated Node Pools + Taints/Tolerations**: Node Pool `prod` diberi taint `env=prod:NoSchedule` agar Pod `qa` tidak pernah berbagi CPU/RAM fisik dengan `prod`.
2. **Default-Deny `NetworkPolicy`** pada setiap namespace (blokir total traffic lintas namespace `qa` ↔ `prod`).
3. **`ResourceQuota` & `LimitRange`** ketat di namespace `qa` (mencegah QA menghabiskan kuota cluster).
4. **Database & Redis Tetap Terpisah Fisik**: `qa` wajib punya instance RDS/Redis sendiri (jangan pernah berbagi DB server yang sama dengan `prod`!).
5. **RBAC Terisolasi**: Tim QA hanya punya `RoleBinding` di namespace `qa`.

> **Aturan Emas Data QA (Kepatuhan UU PDP / OJK)**:
> **JANGAN PERNAH** melakukan `pg_dump` dari RDS Production lalu langsung di-restore mentah ke RDS QA! Data PII nasabah (KTP, nomor HP, alamat, transaksi) wajib melalui pipeline **Data Masking / Anonymization** atau menggunakan **Synthetic Test Data**.

---

## 4. Desain Keamanan Tiap Komponen (FE, BE, QA, Redis, Queue, RDS)

1. **Frontend (`fe-prod`)**:
   - Anggap Frontend sebagai **zona paling terekspos (*semi-trusted*)**.
   - **Tidak boleh** menyimpan API key rahasia, kredensial DB, atau akses jaringan ke Data Subnet.
   - Pasang Security Headers di Ingress/Nginx: `Content-Security-Policy (CSP)`, `Strict-Transport-Security (HSTS)`, `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`.
   - Image minimal (`alpine`/`distroless`), `runAsNonRoot: true`, `readOnlyRootFilesystem: true`.
2. **Backend (`be-prod`)**:
   - Gunakan **ServiceAccount terpisah per microservice** (jangan pakai `default` ServiceAccount! Set `automountServiceAccountToken: false` jika Pod tidak memanggil K8s API).
   - Gunakan **IRSA (AWS) / Workload Identity (GCP/Azure)** untuk akses Secrets Manager/S3 tanpa static key.
   - Pisahkan kredensial DB aplikasi (**DML only**: `SELECT/INSERT/UPDATE/DELETE`) dari kredensial migrasi skema (**DDL**: `CREATE/ALTER` hanya dipakai Kubernetes `Job` saat deployment).
   - Validasi JWT/OAuth2 di Backend, terapkan *circuit breaker*, *timeout*, dan *rate limiting* internal.
3. **QA (`qa`)**:
   - Akses URL QA (`qa.internal.company.com`) **tidak boleh terbuka ke publik** — gunakan Internal Load Balancer + VPN / Zero-Trust Proxy (Cloudflare Access / GCP IAP / AWS Verified Access).
   - Mematikan koneksi ke payment gateway / SMS / email produksi asli (gunakan *sandbox / mock server* agar testing QA tidak mengirim email/tagihan ke nasabah asli!).
4. **Redis / Valkey (Cache & Session Store)**:
   - Letakkan di **Isolated Data Subnet** (nol Public IP).
   - Wajib aktifkan **In-Transit Encryption (TLS)** dan **At-Rest Encryption (KMS)**.
   - Aktifkan **Redis ACL (Redis 6+)** dengan user khusus per service + matikan perintah berbahaya (`FLUSHALL`, `FLUSHDB`, `CONFIG`, `DEBUG`, `KEYS`) via rename/ACL!
   - Gunakan **Replication Group Multi-AZ** dengan *automatic failover*.
5. **Message Broker (Kafka / RabbitMQ / SQS)**:
   - Wajib **TLS** + autentikasi (**SASL/SCRAM** atau **AWS IAM Auth** di MSK) + **Topic/Queue ACL** (Service A hanya boleh *produce* ke topic `orders`, Service B hanya boleh *consume* dari `orders`).
   - Pasang **Dead-Letter Queue (DLQ)** untuk pesan gagal dan enkripsi payload sensitif.
6. **Database / RDS (PostgreSQL / MySQL)**:
   - **Isolated Data Subnet**, `PubliclyAccessible = false`, **Multi-AZ HA**, **Automated Backup + PITR**, **Deletion Protection = true**.
   - Cloud Security Group hanya menerima port `5432`/`3306` dari **Security Group Node Pool `be-prod`** (bukan seluruh CIDR VPC!).
   - Wajibkan **`rds.force_ssl = 1`** (TLS in-transit) dan enkripsi **KMS** (at-rest).
   - Gunakan **RDS Proxy / PgBouncer** untuk mencegah *connection exhaustion* saat Pod backend auto-scale cepat.
   - Rotasi password otomatis via **Secrets Manager + External Secrets Operator (ESO)** (atau gunakan **IAM Database Authentication**).

---

## 5. Implementasi Manifest Keamanan K8s (`NetworkPolicy`, RBAC, ExternalSecret)

> **Prasyarat**: Pastikan cluster K8s menggunakan CNI yang mendukung `NetworkPolicy` (seperti **Cilium**, **Calico**, atau **AWS VPC CNI Network Policy**).

### 5.1. Default-Deny All di Namespace `fe-prod`, `be-prod`, & `qa`
```yaml
# Terapkan ke SETIAP namespace (fe-prod, be-prod, qa)!
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-all
  namespace: fe-prod
spec:
  podSelector: {}
  policyTypes:
    - Ingress
    - Egress
```

### 5.2. Strict `NetworkPolicy` untuk Frontend (`fe-prod`) — Blokir Akses ke DB & Redis!
```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-fe-strict
  namespace: fe-prod
spec:
  podSelector:
    matchLabels:
      app: web-frontend
  policyTypes:
    - Ingress
    - Egress
  ingress:
    # Hanya boleh menerima traffic dari Ingress Controller!
    - from:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: ingress-system
      ports:
        - protocol: TCP
          port: 3000
  egress:
    # 1. Izinkan resolusi DNS ke CoreDNS
    - to:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: kube-system
          podSelector:
            matchLabels:
              k8s-app: kube-dns
      ports:
        - protocol: UDP
          port: 53
        - protocol: TCP
          port: 53
    # 2. HANYA boleh memanggil Backend API di namespace be-prod port 8080!
    #    (Akses ke Redis 6379 & RDS 5432 otomatis DITOLAK!)
    - to:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: be-prod
          podSelector:
            matchLabels:
              tier: backend-api
      ports:
        - protocol: TCP
          port: 8080
```

### 5.3. Strict `NetworkPolicy` untuk Backend (`be-prod`) — Hanya Ke Data Subnet (Redis & RDS)
```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-be-strict
  namespace: be-prod
spec:
  podSelector:
    matchLabels:
      tier: backend-api
  policyTypes:
    - Ingress
    - Egress
  ingress:
    # Boleh dipanggil oleh Ingress Controller (/api/*) dan Frontend (fe-prod)
    - from:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: ingress-system
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: fe-prod
          podSelector:
            matchLabels:
              app: web-frontend
      ports:
        - protocol: TCP
          port: 8080
  egress:
    # 1. DNS
    - to:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: kube-system
          podSelector:
            matchLabels:
              k8s-app: kube-dns
      ports:
        - protocol: UDP
          port: 53
    # 2. Hanya boleh konek ke Isolated Data Subnet (10.20.30.0/24) untuk Redis & RDS!
    - to:
        - ipBlock:
            cidr: 10.20.30.0/24
      ports:
        - protocol: TCP
          port: 6379   # Managed Redis (TLS)
        - protocol: TCP
          port: 5432   # Managed RDS PostgreSQL (TLS)
    # 3. HTTPS keluar (misal Cloud APIs / Payment Gateway)
    - to:
        - ipBlock:
            cidr: 0.0.0.0/0
            except:
              - 10.0.0.0/8       # Blokir lateral movement ke jaringan privat internal lain!
              - 169.254.169.254/32 # Blokir akses langsung IMDS metadata!
      ports:
        - protocol: TCP
          port: 443
```

### 5.4. Enforce Pod Security Standards (`restricted`) & RBAC Khusus Tim QA
```yaml
# Label Namespace untuk memaksa standar Pod Security "restricted" bawaan Kubernetes!
apiVersion: v1
kind: Namespace
metadata:
  name: be-prod
  labels:
    pod-security.kubernetes.io/enforce: restricted
    pod-security.kubernetes.io/audit: restricted
    pod-security.kubernetes.io/warn: restricted
---
# RBAC Least-Privilege untuk QA Engineer: HANYA boleh inspect & lihat log di namespace `qa`!
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: qa-engineer-role
  namespace: qa
rules:
  - apiGroups: [""]
    resources: ["pods", "pods/log", "services", "events"]
    verbs: ["get", "list", "watch"]
  - apiGroups: ["apps"]
    resources: ["deployments"]
    verbs: ["get", "list", "watch"]
  # Sengaja TIDAK diberi akses ke `secrets` agar kredensial QA tidak mudah dicuri!
```

### 5.5. Injeksi Kredensial Redis & RDS Aman via `ExternalSecret` (Nol Secret di Git!)
```yaml
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: be-prod-datastore-creds
  namespace: be-prod
spec:
  refreshInterval: 15m # Otomatis sinkron saat Secrets Manager merotasi password!
  secretStoreRef:
    name: aws-secretsmanager-prod
    kind: ClusterSecretStore
  target:
    name: be-prod-datastore-creds
  data:
    - secretKey: DATABASE_URL
      remoteRef:
        key: prod/backend/rds-dml-user
        property: connection_uri
    - secretKey: REDIS_AUTH_TOKEN
      remoteRef:
        key: prod/backend/redis-acl
        property: password
```

---

## 6. 3 Use Case Nyata (Skenario Serangan, QA Automation, & DB Migration)

### Use Case 1: Penyerang Berhasil Melakukan RCE/SSRF pada Container Frontend (`fe-prod`)
- **Skenario**: Celah *zero-day* di library Frontend memungkinkan penyerang menjalankan perintah di dalam Pod `fe-prod` untuk mencuri data database atau kredensial IAM.
- **Bagaimana Topologi Ini Menahannya (*Defense-in-Depth*)**:
  1. Penyerang mencoba menulis malware ke disk → **DITOLAK** oleh `readOnlyRootFilesystem: true` & `runAsNonRoot: true`.
  2. Penyerang mencoba mengakses metadata cloud `169.254.169.254` → **DITOLAK** oleh IMDSv2 + `NetworkPolicy` egress block.
  3. Penyerang mencoba konek ke RDS (`5432`) atau Redis (`6379`) → **DITOLAK** oleh `NetworkPolicy` (`fe-prod` hanya boleh ke `be-prod:8080`) + Cloud Security Group.
  4. **Falco (eBPF)** mendeteksi spawn shell/scanning mencurigakan di Pod Frontend dan mengirim alert *Critical* ke SOC dalam hitungan detik → Pod diisolasi & dibunuh.

### Use Case 2: Eksekusi Automation & Load Testing oleh Tim QA (`qa`)
- **Skenario**: Tim QA menjalankan ribuan transaksi otomatis (Playwright/k6) untuk menguji fitur *checkout* & *claims* baru.
- **Bagaimana Topologi Ini Menjamin Keamanan**:
  - Traffic QA masuk melalui **Internal LB** (hanya dari VPN kantor / CI runner), terisolasi di **Cluster/VPC Non-Prod** sehingga lonjakan CPU/RAM tidak menyentuh Production sama sekali.
  - Database QA berisi data hasil **masking/synthetic** (nol data pribadi asli nasabah) dan outbound ke email/SMS/payment diarahkan ke *mock endpoint*.

### Use Case 3: Deploy Versi Baru dengan Migrasi Skema Database RDS
- **Skenario**: Rilis `v2.4.0` menambah kolom baru pada tabel PostgreSQL (mengikuti pola *Expand and Contract*).
- **Alur Aman di Kubernetes**:
  1. GitOps (Argo CD **PreSync Hook**) menjalankan `Job` bernama `db-migrator` menggunakan ServiceAccount & `ExternalSecret` dengan user DB khusus **DDL** (`ALTER TABLE`).
  2. Setelah `db-migrator` sukses (`Exit 0`), Argo CD melanjutkan *Rolling Update* (`maxUnavailable: 0`) pada Deployment `be-prod` yang berjalan memakai user DB **DML-Only** (sehingga jika suatu hari aplikasi terkena SQL Injection, penyerang tetap **tidak bisa melakukan `DROP TABLE` atau `ALTER SCHEMA`**!).
  3. Setelah `be-prod` sehat (`/ready` OK), Deployment `fe-prod` diperbarui.

---

## 7. Checklist Audit Keamanan Topologi K8s

- [ ] **Edge & Origin**: WAF aktif (`Block` mode untuk OWASP CRS & Rate Limit), Origin LB dikunci (Prefix List + `X-Origin-Verify`), nol Public IP pada Worker Node, Redis, & RDS.
- [ ] **Zero-Trust Network**: **Default-Deny `NetworkPolicy`** terpasang di semua namespace; `fe-prod` **terbukti gagal** ping/telnet ke Redis (`6379`) & RDS (`5432`).
- [ ] **Cluster & Pod Hardening**: Private K8s API Endpoint, `PodSecurityStandards: restricted`, `readOnlyRootFilesystem: true`, `drop: ["ALL"]`, `automountServiceAccountToken: false`, image bertanda tangan (**Cosign + Kyverno**).
- [ ] **Isolasi QA vs Prod**: Akun/VPC/Cluster terpisah (atau dedicated tainted node pool + strict NetworkPolicy), akses QA hanya lewat VPN/IAP, **nol data produksi mentah di QA**.
- [ ] **Datastore Hardening**: Redis wajib **TLS + ACL** (matikan `FLUSHALL`/`CONFIG`), RDS wajib **Force SSL + KMS + Multi-AZ + Deletion Protection + pemisahan user DDL vs DML**.
- [ ] **Secrets & Runtime**: Nol secret statis di Git (pakai **ESO + Secrets Manager + IRSA/Workload Identity**) dan **Falco eBPF** aktif memantau anomali runtime menuju SIEM/SOC.
