# Panduan Lengkap Software Deployments dalam DevOps (Referensi Octopus Deploy)

Panduan komprehensif dalam Bahasa Indonesia yang merangkum dan menjabarkan konsep **Software Deployments** berdasarkan panduan DevOps dari [Octopus Deploy (`octopus.com/devops/software-deployments`)](https://octopus.com/devops/software-deployments/) — mulai dari dasar pipeline deployment, strategi rilis (*Rolling, Blue-Green, Canary, Feature Flags*), **Zero-Downtime Deployment**, **Database Deployment (*Expand & Contract*)**, **Rollback vs Roll Forward**, hingga metrik DORA dan kaitannya dengan IaC.

---

## Daftar Isi

1. [Apa Itu Software Deployment dalam DevOps?](#1-apa-itu-software-deployment-dalam-devops)
2. [Prinsip Emas & Komponen Utama Deployment Pipeline](#2-prinsip-emas--komponen-utama-deployment-pipeline)
3. [Strategi & Pola Deployment (Deployment Patterns)](#3-strategi--pola-deployment-deployment-patterns)
4. [Cara Mencapai Zero-Downtime Deployment](#4-cara-mencapai-zero-downtime-deployment)
5. [Database Deployments: Tantangan Sistem Stateful](#5-database-deployments-tantangan-sistem-stateful)
6. [Strategi Rollback vs Roll Forward](#6-strategi-rollback-vs-roll-forward)
7. [Peran Octopus Deploy, GitOps, & Hubungannya dengan IaC](#7-peran-octopus-deploy-gitops--hubungannya-dengan-iac)
8. [Mengukur Keberhasilan Deployment (Metrik DORA) & Checklist Produksi](#8-mengukur-keberhasilan-deployment-metrik-dora--checklist-produksi)

---

## 1. Apa Itu Software Deployment dalam DevOps?

**Software Deployment** adalah serangkaian aktivitas terstruktur untuk memindahkan perangkat lunak (aplikasi, layanan, perubahan konfigurasi, maupun pembaruan skema database) dari lingkungan pengembangan agar berjalan secara andal di lingkungan target (**Development → Test → Staging → Production**).

### Membedakan *Build*, *Release*, dan *Deployment*

Sering kali ketiga istilah ini tertukar, padahal pemisahannya sangat penting dalam praktik DevOps modern:

| Istilah | Pengertian | Contoh |
| :--- | :--- | :--- |
| **Build (CI)** | Mengompilasi source code, menjalankan unit test, lalu membungkusnya menjadi **artefak imutabel** (Docker image, `.zip`/`.nupkg`, JAR, Helm chart). | GitHub Actions / Jenkins menghasilkan image `myapp:1.4.2`. |
| **Release** | Satu snapshot versi tertentu yang mengikat **artefak imutabel + versi skrip deployment + snapshot konfigurasi/variabel**. Dalam konteks bisnis, *Release* juga berarti membukakan fitur kepada pengguna akhir. | Release `v1.4.2` siap dipromosikan lintas environment. |
| **Deployment (CD)** | Tindakan mengeksekusi/menaruh sebuah *Release* ke suatu **Environment** target tertentu. | Men-deploy `v1.4.2` ke `Staging`, lalu mempromosikannya ke `Production`. |

### Posisi Deployment dalam Siklus CI/CD

```text
  [ Continuous Integration (CI) ]                 [ Continuous Delivery / Deployment (CD) ]
  (GitHub Actions, GitLab CI, Jenkins)            (Octopus Deploy, Argo CD, Spinnaker, CD Pipeline)
+-------------------------------------+         +---------------------------------------------------+
| Commit -> Build -> Unit Test ->     | ------> | Ambil Artefak -> Inject Config/Secret per Env ->  |
| Scan VA -> Publish Immutable Package|         | Deploy ke Dev -> Test -> Staging -> [Approval] -> |
+-------------------------------------+         | Production + Smoke Test + Monitoring              |
                                                +---------------------------------------------------+
```

- **Continuous Delivery**: Setiap perubahan yang lolos uji *siap* di-deploy ke Production kapan saja, tetapi eksekusi akhir ke Production membutuhkan **persetujuan manual** (*manual approval / business decision*).
- **Continuous Deployment**: Seluruh perubahan yang lolos pengujian otomatis langsung di-deploy hingga ke Production **tanpa campur tangan manusia**.

---

## 2. Prinsip Emas & Komponen Utama Deployment Pipeline

Panduan DevOps Octopus menekankan beberapa prinsip fundamental agar deployment bebas stres dan minim kegagalan:

### 2.1. Empat Prinsip Emas
1. **Build Once, Deploy Many (Artefak Imutabel)**:
   Jangan mengompilasi ulang source code untuk setiap environment! Bangun **satu artefak** (misal `app:1.4.2`), uji artefak *yang persis sama* di `Dev` → `Test` → `Staging`, lalu promosikan artefak tersebut ke `Production`.
2. **Satu Proses Deployment yang Sama untuk Semua Environment (*Single Deployment Process*)**:
   Gunakan langkah/skrip deployment yang **identik** dari `Dev` hingga `Production`. Dengan begitu, pada saat kode tiba di `Production`, skrip deployment Anda sudah teruji puluhan kali di environment bawahnya!
3. **Pisahkan Kode dari Konfigurasi (*Configuration Management*)**:
   Jangan pernah menanamkan *connection string*, URL API, atau password di dalam artefak kode. Simpan konfigurasi sebagai **Scoped Variables** (variabel yang diikat ke environment/target tertentu) dan suntikkan secara otomatis saat deployment.
4. **Deploy Kecil & Sering (*Small, Frequent Batches*)**:
   Rilis besar (*big-bang*) setiap 3 bulan mengumpulkan ratusan perubahan sekaligus sehingga saat terjadi error sangat sulit dilacak. Rilis kecil setiap hari/minggu jauh lebih aman dan mudah diinvestigasi.

### 2.2. Komponen Utama dalam Pipeline Deployment
- **Environments**: Pengelompokan logis infrastruktur sesuai tahap promosi (`Dev`, `QA/Test`, `Staging/UAT`, `Production`).
- **Deployment Targets**: Tujuan fisik/logis tempat aplikasi berjalan — bisa berupa VM/Server On-Premise (via SSH atau agent *Tentacle*), Cluster **Kubernetes**, **Cloud PaaS** (Azure App Service, AWS ECS/Lambda), hingga perangkat Edge.
- **Approvals & Governance**: Gerbang kendali sebelum masuk Production (misal *Manual Intervention*, integrasi tiket Change Management/ServiceNow/Jira, *deployment freeze windows*, dan **Audit Trail** lengkap siapa men-deploy apa & kapan).
- **Runbooks (Day-2 Operations)**: Otomatisasi tugas operasional rutin & darurat di luar siklus rilis aplikasi (misal *restart service*, *database failover*, *clear cache*, *scaling darurat*, atau *backup on-demand*) yang bisa dijalankan tim Ops/Support dengan aman & teraudit.

---

## 3. Strategi & Pola Deployment (Deployment Patterns)

Memilih strategi deployment yang tepat menentukan seberapa besar risiko downtime dan dampaknya ke pengguna.

### 3.1. Recreate (*Big-Bang*) Deployment
- **Cara kerja**: Matikan seluruh server versi lama (`v1`), lalu nyalakan seluruh server versi baru (`v2`).
- **Kelebihan**: Paling sederhana, tidak butuh kapasitas server ekstra, tidak ada 2 versi berjalan bersamaan.
- **Kekurangan**: **Pasti ada downtime** selama proses stop & start.
- **Cocok untuk**: Environment `Dev`/`Test`, aplikasi internal dengan *maintenance window*, atau aplikasi legacy yang tidak mendukung multi-versi paralel.

---

### 3.2. Rolling Deployment
- **Cara kerja**: Memperbarui server/pod **secara bertahap** (satu per satu atau per kelompok/*batch*) sambil sisanya tetap melayani traffic pengguna.

```text
Awal:     [v1] [v1] [v1] [v1]
Tahap 1:  [v2] [v1] [v1] [v1]   (Node 1 keluar LB -> update -> health check -> masuk LB)
Tahap 2:  [v2] [v2] [v1] [v1]
Selesai:  [v2] [v2] [v2] [v2]
```

- **Kelebihan**: **Zero downtime**, tidak memerlukan biaya 2x lipat infrastruktur penuh.
- **Kekurangan**: Versi `v1` dan `v2` berjalan bersamaan selama rollout (API & DB **harus backward-compatible**); rollback lebih lambat karena harus di-roll balik satu per satu.
- **Cocok untuk**: Mayoritas aplikasi web/API modern dan deployment standar Kubernetes.

---

### 3.3. Blue-Green (*Red-Black*) Deployment
- **Cara kerja**: Menyiapkan **dua lingkungan produksi yang identik** — **Blue** (versi aktif `v1` yang menerima traffic user) dan **Green** (versi baru `v2` yang di-deploy & diuji secara terisolasi). Setelah lolos uji, Load Balancer / Router langsung mengalihkan 100% traffic dari Blue ke Green.

```text
                    +---(100% Traffic)---> [ BLUE  (v1 - Lama / Standby Rollback) ]
 [ Load Balancer ] -+
                    +---(Switch 100%!)---> [ GREEN (v2 - Baru / Aktif)            ]
```

- **Kelebihan**: **Zero downtime**, pengujian dilakukan di lingkungan identik produksi sebelum user terkena dampak, dan **Rollback instan** (tinggal arahkan Load Balancer kembali ke Blue dalam hitungan detik!).
- **Kekurangan**: Biaya infrastruktur sementara menjadi **2x lipat** (bisa ditekan dengan membuat lingkungan Green secara dinamis pakai Terraform/IaC lalu menghancurkan Blue setelah stabil); sinkronisasi database tetap perlu perhatian khusus.
- **Cocok untuk**: Aplikasi kritikal (e-commerce, fintech, perbankan) yang butuh *instant rollback* dan zero downtime ketat.

---

### 3.4. Canary Deployment
- **Cara kerja**: Mengarahkan sebagian kecil traffic pengguna nyata (misal **5%**) ke versi baru (`v2`), sementara **95%** tetap di versi lama (`v1`). Tim memantau metrik (*error rate*, *latency*, CPU, log). Jika sehat, traffic dinaikkan bertahap: `5% → 25% → 50% → 100%`. Jika error melonjak, 5% traffic langsung dikembalikan ke `v1`.

```text
                    +---(95% Traffic)---> [ Stable (v1) ]
 [ Router / Mesh ] -+
                    +---( 5% Traffic)---> [ Canary (v2) ] -> Pantau Error & Latency
```

- **Kelebihan**: **Blast radius paling kecil** — masalah nyata di produksi hanya berdampak pada persentase kecil pengguna.
- **Kekurangan**: Membutuhkan *traffic routing* canggih (Service Mesh seperti Istio/Linkerd, ALB weighted target groups, atau Ingress Controller) dan **observability/monitoring yang matang**.
- **Cocok untuk**: Aplikasi berskala besar dengan traffic tinggi dan tim SRE/observability yang sudah mapan.

---

### 3.5. Feature Flags (*Feature Toggles*)
- **Cara kerja**: Memisahkan **Deployment** (kode sudah masuk Production dalam keadaan nonaktif/*dark launch*) dari **Release** (mengaktifkan fitur untuk user internal, beta tester, atau 100% publik melalui saklar konfigurasi seperti LaunchDarkly, Unleash, atau OpenFeature).
- **Kelebihan**: Memungkinkan **kill-switch instan** (mematikan fitur bermasalah tanpa re-deploy!), mendukung *trunk-based development* dan A/B testing.
- **Kekurangan**: Menambah kompleksitas percabangan kode (*if/else*); flag lama yang sudah 100% rilis **wajib dibersihkan** agar tidak menjadi *technical debt*.

---

### 3.6. Multi-Tenant Deployment
- **Cara kerja**: Merilis aplikasi yang sama kepada banyak *tenant* (pelanggan korporat, cabang, atau region) yang masing-masing punya database/domain/konfigurasi terisolasi — sering dikombinasikan dengan **ring deployment** (deploy dulu ke *Early Adopters* / *Internal Tenant*, baru ke *Enterprise Tenants*).

---

### Tabel Perbandingan Strategi Deployment

| Strategi | Downtime | Kecepatan Rollback | Biaya Infrastruktur Tambahan | Kompleksitas |
| :--- | :--- | :--- | :--- | :--- |
| **Recreate (Big-Bang)** | Ya | Lambat (re-deploy ulang) | Tidak ada | Sangat rendah |
| **Rolling** | Tidak (dengan LB draining) | Sedang (roll balik bertahap) | Rendah (0–25% ekstra) | Rendah–Sedang |
| **Blue-Green** | Tidak | **Sangat Cepat (Instan)** | Tinggi (2x saat cutover) | Sedang |
| **Canary** | Tidak | **Sangat Cepat** (alihkan traffic balik) | Rendah | Tinggi (butuh routing + telemetry) |
| **Feature Flags** | Tidak | **Instan (Matikan Toggle)** | Tidak ada | Sedang (perlu disiplin hapus flag lama) |

---

## 4. Cara Mencapai Zero-Downtime Deployment

Agar pengguna tidak pernah melihat layar *502 Bad Gateway* atau sesi terputus selama deployment berlangsung, ikuti pola 4 langkah terintegrasi Load Balancer:

1. **Deregister Target**: Pipeline mengeluarkan 1 node/instance (misal 1 EC2 dari AWS ALB Target Group atau 1 Pod dari Kubernetes Service).
2. **Graceful Connection Draining**: Load Balancer berhenti mengirim request baru ke node tersebut, namun **menunggu request aktif selesai** (misal 30–60 detik) sebelum proses aplikasi dihentikan (*SIGTERM graceful shutdown*).
3. **Update & Health Check (Smoke Test)**: Node diperbarui ke versi baru, dinyalakan kembali, lalu pipeline menembak endpoint `/healthz` atau `/ready` untuk memastikan aplikasi benar-benar sehat dan siap menerima traffic.
4. **Re-Register ke Pool**: Node dimasukkan kembali ke Load Balancer, lalu proses diulang untuk node berikutnya.

**Syarat Arsitektur Pendukung Zero-Downtime:**
- **Stateless Application**: Simpan *user session* di luar server aplikasi (misal **Redis / Memcached**), bukan di memori/disk lokal server.
- **Backward-Compatible Contracts**: Saat `v1` dan `v2` hidup berdampingan (Rolling/Canary), API, message queue payload, dan skema database harus kompatibel dengan kedua versi.

---

## 5. Database Deployments: Tantangan Sistem Stateful

Octopus menegaskan bahwa **database adalah bagian tersulit dalam software deployment** karena database bersifat **stateful** (menyimpan data transaksi yang terus bertambah setiap detik).

### Pola Emas: *Expand and Contract* (*Parallel Change*)

Jangan pernah langsung mengubah nama kolom (`ALTER TABLE RENAME COLUMN`) atau menghapus kolom (`DROP COLUMN`) di saat kode lama masih aktif! Gunakan 3 fase bertahap:

```text
Contoh Kasus: Mengubah kolom `full_name` menjadi `first_name` + `last_name` TANPA downtime

FASE 1 — EXPAND (Deploy 1):
  • Tambah kolom baru `first_name` & `last_name` (nullable). Kolom lama `full_name` TETAP ADA.
  • Deploy kode app v2 yang menulis ke KEDUA struktur (dual-write) & membaca dari yang tersedia.

FASE 2 — MIGRATE (Background Job):
  • Jalankan script backfill secara bertahap (per batch kecil) memindahkan data lama dari
    `full_name` -> `first_name` & `last_name`.
  • Deploy kode app v3 yang hanya membaca & menulis ke `first_name` & `last_name`.

FASE 3 — CONTRACT (Deploy 3, setelah 100% stabil):
  • Hapus kolom lama `full_name` (`DROP COLUMN`). Tidak ada lagi kode yang mengaksesnya!
```

### Praktik Terbaik Database Deployment Lainnya
- **Pisahkan Migrasi Skema dari Rilis Aplikasi (*Decoupled / 3-Minute Recovery*)**: Jalankan perubahan skema *additive* (tambah tabel/kolom/index secara online) beberapa jam atau hari *sebelum* merilis kode aplikasi yang memakainya.
- **Gunakan Tool Migrasi Berbasis Versi**: Flyway, Liquibase, DbUp, Prisma Migrate, atau Alembic — seluruh perubahan SQL wajib masuk Git (*Database as Code*).
- **Hal yang WAJIB Dihindari saat Jam Sibuk**:
  - `ALTER TABLE ... ADD COLUMN ... NOT NULL` tanpa default/instant algorithm pada tabel jutaan baris (memicu **full table lock** → aplikasi hang!).
  - Menghapus kolom atau mengubah tipe data secara destruktif dalam satu kali rilis bersama kode baru.

---

## 6. Strategi Rollback vs Roll Forward

Saat deployment di Production bermasalah, tim dihadapkan pada dua pilihan:

### 6.1. Rollback (Kembali ke Versi Sebelumnya)
- **Kapan Aman Dilakukan?**
  - Perubahan murni pada kode *stateless*, tampilan UI/CSS, atau perubahan konfigurasi yang tidak mengubah skema data.
  - Pada Blue-Green / Canary, cukup mengembalikan routing Load Balancer ke versi `v1`, atau di Octopus cukup klik **Redeploy** pada Release stabil sebelumnya.
- **Jebakan Rollback Database**:
  **JANGAN** mengandalkan *restore backup database* sebelum deployment untuk melakukan rollback! Jika deployment gagal setelah 15 menit berjalan dan Anda me-restore backup 15 menit lalu, **seluruh pesanan, pembayaran, dan transaksi pengguna selama 15 menit tersebut akan hilang permanen (data loss)!**

### 6.2. Roll Forward (*Fix Forward* — Strategi Modern)
- Untuk perubahan yang sudah menyentuh database atau terkopel erat, strategi yang jauh lebih aman adalah **Roll Forward**:
  - Matikan fitur bermasalah via **Feature Flag**, atau
  - Segera buat **hotfix patch kecil** (`v1.4.3`), uji lewat pipeline otomatis yang cepat, lalu deploy maju untuk memperbaiki bug tanpa menyentuh data produksi yang sudah masuk.

---

## 7. Peran Octopus Deploy, GitOps, & Hubungannya dengan IaC

Bagaimana posisi **IaC** (Terraform, OpenTofu, CloudFormation, Azure Bicep) dibandingkan **CD Platform** seperti **Octopus Deploy**?

```text
+----------------------------------+        +------------------------------------+
| Infrastructure as Code (IaC)     |        | Continuous Delivery (CD)           |
| Terraform / OpenTofu / Bicep /   | -----> | Octopus Deploy / Argo CD /         |
| CloudFormation / Ansible         |        | GitHub Actions / GitLab CD         |
+----------------------------------+        +------------------------------------+
  • Membangun VPC, Cluster K8s,               • Mengorkestrasi rilis aplikasi
    VM, Database, Load Balancer                 lintas Dev -> Staging -> Prod
  • Mengelola IAM/RBAC & Network              • Mengelola Release Versioning,
                                                Approvals, Multi-Tenant & Runbooks
```

- **Octopus Deploy dapat mengeksekusi Terraform/CloudFormation/Bicep** langsung sebagai salah satu *deployment step* (sehingga perubahan infra dan aplikasi bisa terorkestrasi dalam satu *Release* dan teraudit rapi), atau berjalan terpisah di belakang pipeline IaC.
- **Config as Code & GitOps**: Octopus mendukung penyimpanan konfigurasi deployment process dalam kode (OCL/Git) maupun integrasi GitOps untuk Kubernetes agar Git menjadi *Single Source of Truth*.

---

## 8. Mengukur Keberhasilan Deployment (Metrik DORA) & Checklist Produksi

### 8.1. Empat Metrik DORA (*DevOps Research and Assessment*)

Untuk mengetahui apakah proses *software deployment* tim Anda sudah sehat dan berkinerja tinggi (*elite performer*), ukur 4 metrik berikut:

| Metrik DORA | Pertanyaan yang Dijawab | Target Tim Berkinerja Tinggi |
| :--- | :--- | :--- |
| **Deployment Frequency** | Seberapa sering kode berhasil di-deploy ke Production? | *On-demand* (beberapa kali per hari) |
| **Lead Time for Changes** | Berapa lama waktu dari kode di-commit hingga berjalan di Production? | Kurang dari 1 hari (bahkan < 1 jam) |
| **Change Failure Rate (CFR)** | Berapa persen deployment ke Production yang menyebabkan insiden/rollback/hotfix? | 0% – 15% |
| **Failed Deployment Recovery Time (MTTR)** | Berapa cepat layanan pulih saat terjadi kegagalan di Production? | Kurang dari 1 jam |

### 8.2. Checklist Kesiapan Software Deployment di Produksi

- [ ] **Artefak Imutabel**: Paket/image yang masuk Production 100% identik (digest/versi sama) dengan yang lolos pengujian di Staging.
- [ ] **Otomatisasi End-to-End**: Tidak ada langkah manual copy-paste file via FTP/RDP atau edit config langsung di server produksi.
- [ ] **Secret & Config Terkelola**: Semua rahasia disuntikkan aman via Vault / Secret Manager / Scoped Encrypted Variables.
- [ ] **Strategi Zero-Downtime Aktif**: Menggunakan Rolling + Connection Draining, Blue-Green, atau Canary + endpoint `/healthz` & `/ready`.
- [ ] **Migrasi Database Backward-Compatible**: Mengikuti pola *Expand and Contract*, bebas *table lock*, dan terversi di Git.
- [ ] **Rencana Pemulihan Jelas**: Sudah tahu apakah akan memakai *Feature Flag kill-switch*, *instant traffic switchback*, atau *Roll Forward* jika metrik error naik.
- [ ] **Observability & Audit Trail**: Log, metrik (*error rate, latency*), alert otomatis aktif sesudah deploy, serta tercatat siapa men-deploy versi berapa dan kapan.
