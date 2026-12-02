# Bedah Job Description & Use Case Nyata: Lead of Cloud Solution Architecture (Sektor Asuransi / FSI)

> **Catatan**: Dokumen ini membahas peran **Lead of Cloud Solution Architecture** di sebuah **Perusahaan Asuransi / Jasa Keuangan (FSI — teregulasi OJK & UU PDP)** dengan nama perusahaan disamarkan sepenuhnya. Fokus dokumen adalah bedah mendalam setiap tanggung jawab (*Key Responsibilities*), kualifikasi (*Requirements*), serta contoh **use case arsitektur nyata** untuk industri asuransi/keuangan.

---

## Daftar Isi

1. [Ringkasan Peran (Role Overview)](#1-ringkasan-peran-role-overview)
2. [Bedah 10 Key Responsibilities: Penjelasan & Use Case Nyata](#2-bedah-10-key-responsibilities-penjelasan--use-case-nyata)
3. [Bedah Kualifikasi & Kompetensi Inti (Requirements Breakdown)](#3-bedah-kualifikasi--kompetensi-inti-requirements-breakdown)
4. [3 Studi Kasus Arsitektur End-to-End di Industri Asuransi / FSI](#4-3-studi-kasus-arsitektur-end-to-end-di-industri-asuransi--fsi)
5. [KPI, SLA Management, & Tata Kelola (Governance)](#5-kpi-sla-management--tata-kelola-governance)
6. [Kisi-Kisi Persiapan Interview Teknis & Kepemimpinan](#6-kisi-kisi-persiapan-interview-teknis--kepemimpinan)

---

## 1. Ringkasan Peran (Role Overview)

- **Posisi**: Lead of Cloud Solution Architecture (Divisi ICT — Domain Architects)
- **Level & Fokus**: **Kepemimpinan Strategis & Teknis** (*Strategic Technical Leadership*). Bukan sekadar *hands-on engineer* yang menulis skrip harian, melainkan pengambil keputusan arsitektur cloud di level organisasi, pembina tim *Solution Architects*, sekaligus jembatan antara **unit bisnis** (klaim, polis, bancassurance, e-commerce, aktuaria) dan **tim implementasi teknis** (DevOps, Cloud Engineer, Security, App Dev).
- **Konteks Industri (Asuransi / FSI)**:
  - **Regulasi Ketat**: Patuh pada aturan **OJK** (POJK Penyelenggaraan TI, residensi data di Indonesia, manajemen risiko siber, *Disaster Recovery Plan / DRP* wajib uji rutin) dan **UU PDP (Pelindungan Data Pribadi)** karena menyimpan data sensitif nasabah (KTP, rekam medis, finansial, ahli waris).
  - **Sistem Hybrid**: Menggabungkan aplikasi modern (*mobile app*, portal agen, *bancassurance API*, *e-commerce*) dengan sistem inti (*Core Insurance / Legacy Policy Admin System*) yang sering kali masih berjalan di on-premise atau sedang dimodernisasi.

---

## 2. Bedah 10 Key Responsibilities: Penjelasan & Use Case Nyata

### 1. Design and architect comprehensive cloud solutions aligned with business & strategic objectives
- **Penjelasan**: Merancang cetak biru arsitektur end-to-end (*High-Level Design / HLD* & *Solution Architecture Document / SAD*) yang bukan hanya "jalan secara teknis", tetapi langsung menjawab target bisnis (misal mempercepat proses klaim dari 5 hari menjadi < 10 menit, atau meluncurkan kanal *bancassurance* baru).
- **Use Case Nyata**: Bisnis ingin meluncurkan fitur **Digital Claims Submission** (nasabah unggah foto kuitansi rumah sakit lewat mobile app). Anda merancang arsitektur: Mobile App → API Gateway + WAF → Microservices (EKS/AKS) → Object Storage terenkripsi KMS → OCR/AI Pipeline asinkron (Queue/Serverless) → Integrasi ke Core Insurance System melalui Private Link/VPN.

---

### 2. Lead and mentor a team of solution architects and technical professionals
- **Penjelasan**: Memimpin tim *Solution Architects* (junior–senior), menetapkan standar kualitas desain, melakukan *coaching*, *peer review*, serta membangun budaya *knowledge sharing* (misal *Architecture Guild / Tech Talk* dua mingguan).
- **Use Case Nyata**: Seorang *Junior Architect* mengusulkan menaruh database baru langsung di public subnet agar mudah diakses vendor. Anda tidak sekadar menolak, melainkan membimbingnya merancang akses aman via **Private Endpoint + Bastion/VPN + Short-Lived Credentials**, lalu mendokumentasikan pola tersebut sebagai *reference pattern* untuk seluruh tim.

---

### 3. Develop and maintain cloud architecture frameworks, standards, and best practices
- **Penjelasan**: Menyusun "buku pedoman" arsitektur cloud perusahaan (*Cloud Adoption Framework / Landing Zone Standards*): standar penamaan, segmentasi jaringan, *Golden Terraform Modules*, standar enkripsi, katalog layanan cloud yang disetujui (*Approved Services List*), serta pola **Well-Architected Framework** (6 pilar: *Operational Excellence, Security, Reliability, Performance Efficiency, Cost Optimization, Sustainability*).
- **Use Case Nyata**: Membangun **Enterprise Cloud Landing Zone Standard** berbasis IaC (Terraform): setiap proyek baru otomatis mendapat isolasi akun/subscription/project terpisah (`dev`/`uat`/`prod`), guardrails SCP/Azure Policy (larang membuat resource di luar Region Indonesia/Jakarta untuk data sensitif OJK), enkripsi KMS wajib, dan integrasi SIEM terpusat.

---

### 4. Evaluate and recommend cloud platforms, services, and technologies (Cost, Performance, Security)
- **Penjelasan**: Melakukan evaluasi teknis & finansial (*TCO — Total Cost of Ownership*, *Proof of Concept / PoC*, dan *Architecture Decision Record / ADR*) untuk memilih layanan terbaik tanpa *over-engineering* atau membengkakkan biaya cloud.
- **Use Case Nyata**: Tim meminta cluster Kubernetes penuh untuk menjalankan 3 batch job kalkulasi premi bulanan (aktif hanya 2 jam/bulan). Anda mengevaluasi opsi dan merekomendasikan **Serverless Containers / Functions** (AWS Fargate/Lambda, Azure Container Apps, atau GCP Cloud Run) — memangkas biaya infrastruktur > 80% dengan beban operasional mendekati nol dan keamanan lebih terisolasi.

---

### 5. Collaborate with business stakeholders & translate requirements into technical solutions
- **Penjelasan**: Mampu berbicara dalam "bahasa bisnis" (risiko, *time-to-market*, biaya, SLA, pengalaman nasabah) dengan Head of Product, aktuaria, compliance, dan C-level, lalu menerjemahkannya menjadi *Non-Functional Requirements (NFR)* teknis: **RTO, RPO, TPS/concurrency, latency, dan compliance**.
- **Use Case Nyata**: Tim Bancassurance menyatakan *"Partner bank butuh API penerbitan polis real-time yang tidak boleh down saat jam operasional bank."* Anda menerjemahkannya menjadi spesifikasi NFR: Availability **99.95%**, latency P95 **< 300ms**, koneksi privat terenkripsi (mTLS / Direct Connect), Multi-AZ Active-Active, dan *rate limiting* per partner.

---

### 6. Oversee implementation & ensure adherence to architectural principles and governance policies
- **Penjelasan**: Mengawal fase implementasi agar hasil akhir yang dibangun tim DevOps/Developer/Vendor tidak menyimpang (*architecture drift*) dari desain yang disetujui, serta mematuhi kebijakan keamanan dan audit.
- **Use Case Nyata**: Sebelum *go-live* proyek portal agen baru, Anda memimpin **Pre-Production Architecture & Security Sign-Off**: memverifikasi hasil scan IaC (Trivy/Checkov), memastikan tidak ada *hardcoded secret*, memeriksa bukti pengujian failover DR, dan memastikan seluruh resource dibuat via Terraform/CloudFormation (bukan klik manual di console).

---

### 7. Manage cloud infrastructure roadmaps aligned with organisational technology strategy
- **Penjelasan**: Menyusun peta jalan (*roadmap*) jangka menengah–panjang (1–3 tahun): migrasi beban kerja *legacy* (strategi **6R/7R**: *Rehost, Replatform, Refactor, Retain, Retire*), modernisasi ke *cloud-native*, adopsi FinOps, hingga kesiapan AI/Data Platform.
- **Use Case Nyata**: Menyusun **Roadmap 18 Bulan Modernisasi Infrastruktur**:
  - *Q1–Q2*: Penguatan Landing Zone, Multi-Region DR Indonesia, & migrasi seluruh infra manual ke Terraform IaC.
  - *Q3–Q4*: Dekomposisi modul monolith (klaim & notifikasi) ke microservices dengan pola *Strangler Fig* + GitOps.
  - *Q5–Q6*: Implementasi FinOps otomatis (right-sizing, Savings Plans/Reserved Instances) & Data Lakehouse terkelola.

---

### 8. Conduct architectural reviews & guide complex technical decision-making
- **Penjelasan**: Memimpin forum **Architecture Review Board (ARB)** untuk mengevaluasi desain proyek lintas tim, menyelesaikan *trade-off* sulit (misal konsistensi data vs latency, *build vs buy*, multi-cloud vs single-cloud), dan mendokumentasikan keputusan dalam **ADR (Architecture Decision Record)**.
- **Use Case Nyata**: Dua tim berdebat mengenai integrasi antara sistem *Policy Admin* dan *Payment Gateway* (Sinkron REST API vs Asinkron Event-Driven Queue). Di forum ARB, Anda memandu analisis dampak: karena payment gateway pihak ketiga sering mengalami timeout saat jam sibuk, Anda memutuskan pola **Asynchronous Event-Driven (SQS/Service Bus/Kafka + Idempotency Key + DLQ)** agar tidak ada transaksi pembayaran nasabah yang hilang.

---

### 9. Establish and monitor KPIs for cloud solutions
- **Penjelasan**: Menetapkan indikator keberhasilan terukur agar kualitas arsitektur cloud bisa dipertanggungjawabkan secara objektif kepada manajemen (ketersediaan, performa, efisiensi biaya, keamanan, kecepatan rilis).
- **Use Case Nyata**: Membangun **Executive Cloud Scorecard Dashboard** bulanan (detail KPI & SLA dibahas pada [Bagian 5](#5-kpi-sla-management--tata-kelola-governance)).

---

### 10. Stay abreast of emerging cloud technologies and industry trends
- **Penjelasan**: Mengikuti perkembangan cloud & industri (misal *FinOps*, *Zero-Trust Networking*, *Confidential Computing*, *Serverless/Event-Driven*, *GenAI/RAG dengan proteksi privasi data*, *OpenTofu/IaC modern*) secara selektif — bukan ikut tren (*hype-driven*), melainkan mengadopsi teknologi yang benar-benar memberi nilai bisnis dan aman secara regulasi.
- **Use Case Nyata**: Mengevaluasi **Private GenAI / RAG** (misal AWS Bedrock / Azure OpenAI Private Endpoint) agar agen asuransi bisa bertanya soal detail klausul polis secara instan — dengan jaminan **zero data retention** dan data nasabah tidak pernah keluar ke model publik.

---

## 3. Bedah Kualifikasi & Kompetensi Inti (Requirements Breakdown)

| Requirement di JD | Apa yang Sebenarnya Diuji & Harus Dikuasai |
| :--- | :--- |
| **10+ thn IT Architecture (5+ thn Cloud Architecture)** | Pengalaman nyata merancang sistem berskala enterprise (bukan hanya demo/lab), pernah menangani migrasi, insiden besar, *trade-off* bisnis, dan evolusi arsitektur jangka panjang. |
| **Deep expertise AWS / Azure / GCP** | Penguasaan mendalam layanan inti (Compute, K8s, Networking Hub-Spoke, IAM/RBAC, DB HA/DR, WAF, KMS) minimal di 1–2 cloud utama serta paham konsep *multi-cloud / hybrid*. |
| **Leading technical teams & mentoring** | Mampu membangun standar tim, melakukan *design review* konstruktif, menyelesaikan konflik teknis antar tim, dan mengembangkan kapabilitas arsitek junior. |
| **Enterprise Architecture Frameworks & Cloud Design Patterns** | Memahami **TOGAF** / **Zachman** (selaras bisnis-data-aplikasi-teknologi), **Cloud Well-Architected Framework**, serta pola desain: *Strangler Fig*, *Circuit Breaker*, *CQRS/Event Sourcing*, *Bulkhead*, *Saga Pattern*, *Retry with Exponential Backoff*, *Cache-Aside*, *Outbox Pattern*. |
| **Cloud Architecture Certification** | Sertifikasi level profesional: **AWS Solutions Architect Professional**, **Azure Solutions Architect Expert (AZ-305)**, atau **GCP Professional Cloud Architect**. |
| **Scalable, Secure, & HA Enterprise Systems** | Desain Multi-AZ / Multi-Region DR (RTO/RPO ketat), Zero-Trust networking, Defense-in-Depth (CDN → WAF → LB → Private Compute → Isolated DB). |
| **IaC (Terraform / CloudFormation)** | Paham tata kelola IaC skala organisasi: modularisasi (*Golden Modules*), remote state & locking, CI/CD GitOps, drift detection, dan policy-as-code (OPA/Sentinel/Trivy/Checkov). |
| **Security, Compliance, & Governance** | Memahami enkripsi *at-rest/in-transit* (KMS/BYOK), IAM least-privilege, Audit Trail immutable, **POJK TI & Manajemen Risiko Siber**, **UU PDP** (klasifikasi data PII, data residency Indonesia), serta standar **ISO 27001 / CIS Benchmark**. |
| **Communication (Technical & Non-Technical)** | Mampu menyajikan 1 arsitektur yang sama dengan 2 sudut pandang: diagram detail + ADR untuk engineer, serta ringkasan ROI/Risiko/Timeline untuk Direksi & Unit Bisnis. |
| **Insurance / FSI Experience (Preferred)** | Paham proses bisnis inti asuransi (*Underwriting*, *Policy Administration*, *Billing/Premium*, *Claims*, *Bancassurance*, *Agency Portal*, *Actuarial*) dan kehati-hatian terhadap integritas data finansial & audit OJK. |
| **SLA Management & IT Project Management** | Mampu menyusun & memantau **SLA/SLO/SLI**, mengelola *error budget*, mengawal beberapa inisiatif proyek paralel bersama PMO/Vendor, serta mengelola risiko & ketergantungan jadwal. |

---

## 4. 3 Studi Kasus Arsitektur End-to-End di Industri Asuransi / FSI

### Studi Kasus 1: Modernisasi Sistem Polis Legacy ke Cloud (Pola *Strangler Fig* + Hybrid)
- **Masalah Bisnis**: Sistem *Core Policy Admin* lama di on-premise lambat saat traffic tinggi dari kanal e-commerce & bancassurance, tetapi tidak mungkin dimatikan sekaligus (*big-bang* terlalu berisiko).
- **Solusi Arsitektur**:
  ```text
  Mobile / Web / Partner Bank
             │
             ▼
    [ CDN + WAF + API Gateway ]  (mTLS untuk Partner Bank, Rate Limiting, OWASP CRS)
             │
        +----+-----------------------------------+
        | (Routing bertahap via API Gateway)     |
        ▼                                        ▼
  [ Cloud-Native Microservices ]          [ On-Premise Core Insurance ]
  • Quotation & E-Commerce (K8s/Serverless)  (Terhubung via Direct Connect /
  • Digital Claims + OCR Pipeline             ExpressRoute Active-Active + BGP)
  • Event Bus (SQS/Kafka) ◄── CDC Sync ───► [ Legacy Core Database ]
  ```
- **Hasil**: Fitur baru (*Quotation*, *Digital Claims*) langsung menikmati skalabilitas & kecepatan rilis cloud, sambil perlahan memindahkan modul dari sistem lama tanpa mengganggu operasional harian.

---

### Studi Kasus 2: Disaster Recovery (DR) & Kepatuhan Residensi Data OJK
- **Masalah Bisnis**: Regulasi OJK mewajibkan data transaksi & data pribadi nasabah tersimpan di wilayah Indonesia serta sistem kritikal memiliki target **RPO ≤ 15 menit** dan **RTO ≤ 2 jam** dengan uji DR terdokumentasi setiap tahun.
- **Solusi Arsitektur**:
  - **Primary Region**: Region Indonesia (misal AWS Jakarta `ap-southeast-3`, GCP Jakarta `asia-southeast2`, atau Azure Indonesia Central) berjalan **Multi-AZ Active-Active**.
  - **DR Strategy (*Warm Standby* / *Pilot Light*)**: Replikasi database asinkron + backup *immutable* (Object Lock/WORM anti-ransomware) ke lokasi DR kedua; seluruh infrastruktur DR didefinisikan dalam **Terraform IaC** agar dapat di-*scale-up* otomatis lewat *DR Runbook* saat failover.
  - **Governance**: SCP / Azure Policy memblokir pembuatan resource di region tidak disetujui; enkripsi memakai **CMEK/BYOK** (kunci dipegang perusahaan).

---

### Studi Kasus 3: FinOps & Optimasi Biaya Cloud Tanpa Mengorbankan SLA
- **Masalah Bisnis**: Biaya cloud naik 45% dalam 6 bulan akibat *over-provisioning* di lingkungan Dev/UAT dan log yang tidak punya retensi.
- **Solusi Arsitektur**:
  1. Wajibkan **Tagging Policy** (`CostCenter`, `Environment`, `Application`, `Owner`) lewat IaC & cloud policy.
  2. Terapkan **Auto-Start/Stop Schedule** untuk environment `Dev`/`UAT` di luar jam kerja (hemat ~65% biaya non-prod).
  3. Migrasi workload *baseline* produksi yang stabil ke **Savings Plans / Reserved Instances** (hemat 30–40%) dan terapkan **Object Storage Lifecycle** + **Log Retention** (30 hari hot → arsip cold).

---

## 5. KPI, SLA Management, & Tata Kelola (Governance)

Salah satu pertanyaan kunci pada lowongan ini adalah **pengalaman SLA Management** dan **penentuan KPI cloud**. Berikut metrik standar yang ditetapkan oleh seorang *Lead of Cloud Solution Architecture*:

### A. Perbedaan SLI, SLO, dan SLA
- **SLI (*Service Level Indicator*)**: Angka pengukuran nyata (misal: *"99.97% request API `/claims` berhasil HTTP 2xx dengan latency < 300ms bulan ini"*).
- **SLO (*Service Level Objective*)**: Target internal tim teknik (selalu lebih ketat dari SLA, misal **99.95%**) agar tim bereaksi *sebelum* melanggar SLA.
- **SLA (*Service Level Agreement*)**: Komitmen resmi ke bisnis/partner (misal **99.9%** uptime = maksimal downtime ~43 menit/bulan; jika dilanggar ada konsekuensi bisnis/eskalasi).

### B. Contoh KPI Utama Cloud Architecture

| Pilar | KPI / Metrik | Target Contoh |
| :--- | :--- | :--- |
| **Reliability & SLA** | Availability layanan kritikal (Core API, Claims, Portal) | ≥ 99.95% (Multi-AZ) |
| **Disaster Recovery** | Pencapaian RTO & RPO saat simulasi DR tahunan | 100% lulus uji (RTO ≤ 2 jam, RPO ≤ 15 mnt) |
| **Security & Compliance** | Jumlah temuan *Critical/High* IaC & CSPM terbuka > 7 hari | **0** temuan Critical di Production |
| **IaC & Automation** | Persentase infrastruktur cloud yang dikelola via IaC (Terraform/CFN) | ≥ 90% (minim *click-ops* / drift) |
| **Cost Efficiency (FinOps)** | Variansi anggaran cloud bulanan & persentase resource ter-tag | Variansi ≤ ±5%; Tag compliance ≥ 98% |
| **Delivery Speed (DORA)** | *Change Failure Rate* & kecepatan review ARB | CFR < 10%; SLA review desain ARB ≤ 3 hari kerja |

---

## 6. Kisi-Kisi Persiapan Interview Teknis & Kepemimpinan

Gunakan kerangka **STAR (Situation, Task, Action, Result)** untuk menjawab pertanyaan khas posisi *Lead of Cloud Solution Architecture*:

1. **System Design / Architecture Case**:
   - *"Bagaimana Anda merancang arsitektur aplikasi klaim asuransi untuk 1 juta nasabah dengan kepatuhan OJK & UU PDP?"*
   - **Poin wajib disebut**: Klarifikasi NFR (RTO/RPO, TPS, residensi data) → Defense-in-Depth (WAF, Private Subnets, mTLS, KMS/BYOK) → Multi-AZ HA + DR → Async decoupling untuk integrasi *legacy core* → Observability & FinOps.
2. **Governance vs Agility Trade-off**:
   - *"Bagaimana Anda memastikan standar keamanan & arsitektur dipatuhi tanpa memperlambat tim developer?"*
   - **Poin wajib disebut**: Jangan jadi *"polisi birokrasi"*; bangun **Paved Roads / Golden Terraform Modules** dan otomatisasi *security guardrails* di CI/CD (Trivy/Checkov/OPA) sehingga jalan yang aman menjadi jalan yang paling cepat bagi developer.
3. **SLA Management & Insiden Kritis**:
   - *"Ceritakan pengalaman menangani pelanggaran SLA atau insiden besar di cloud."*
   - **Poin wajib disebut**: Mitigasi cepat (*triage & rollback/failover*), komunikasi transparan ke stakeholder bisnis, **Blameless Post-Mortem**, dan perbaikan struktural arsitektur agar tidak terulang.
4. **Stakeholder & Conflict Resolution**:
   - *"Bagaimana Anda menjelaskan keputusan arsitektur mahal (misal Multi-AZ DR) kepada direksi non-teknis?"*
   - **Poin wajib disebut**: Terjemahkan ke **dampak bisnis & risiko finansial** (bandingkan biaya DR bulanan vs potensi kerugian reputasi, denda regulasi OJK, dan hilangnya transaksi saat downtime 1 hari).
5. **Leadership & Mentoring**:
   - *"Bagaimana Anda mengembangkan tim Solution Architect dan menjaga konsistensi keputusan teknis lintas proyek?"*
   - **Poin wajib disebut**: Forum ARB mingguan, template standar **SAD & ADR**, *pair-designing* dengan arsitek junior, dan *blameless architecture reviews*.
