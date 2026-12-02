# Panduan Lengkap GitOps: Konsep, Arsitektur, Argo CD & Flux, Secret Management, Use Case & Troubleshooting

Panduan komprehensif mengenai **GitOps** — pendekatan operasional modern untuk mengelola infrastruktur (*IaC*) dan deployment aplikasi (*Kubernetes / Cloud-Native*) dengan menjadikan **Git sebagai *Single Source of Truth***.

---

## Daftar Isi

1. [Apa Itu GitOps & 4 Prinsip OpenGitOps](#1-apa-itu-gitops--4-prinsip-opengitops)
2. [Push-Based CI/CD vs Pull-Based GitOps](#2-push-based-cicd-vs-pull-based-gitops)
3. [Struktur Repository GitOps yang Baik](#3-struktur-repository-gitops-yang-baik)
4. [Tool GitOps Populer: Argo CD & Flux CD (dengan Contoh Konfigurasi)](#4-tool-gitops-populer-argo-cd--flux-cd-dengan-contoh-konfigurasi)
5. [Mengelola Secret Secara Aman di GitOps](#5-mengelola-secret-secara-aman-di-gitops)
6. [Use Case Nyata GitOps di Produksi](#6-use-case-nyata-gitops-di-produksi)
7. [Cheatsheet CLI `argocd` & `flux`](#7-cheatsheet-cli-argocd--flux)
8. [Troubleshooting Masalah Umum GitOps](#8-troubleshooting-masalah-umum-gitops)

---

## 1. Apa Itu GitOps & 4 Prinsip OpenGitOps

**GitOps** adalah praktik operasional yang menerapkan alur kerja Git (Pull Request, Code Review, Versioning, Audit Trail) untuk mengelola infrastruktur dan deployment aplikasi secara deklaratif dan otomatis.

Menurut standar **CNCF OpenGitOps**, sebuah sistem disebut GitOps jika memenuhi **4 Prinsip Utama**:

1. **Declarative (Deklaratif)**: Seluruh kondisi akhir sistem yang diinginkan (*desired state* — manifest Kubernetes, Helm values, konfigurasi IaC) ditulis secara deklaratif, bukan skrip imperatif.
2. **Versioned and Immutable (Terversi & Imutabel)**: *Desired state* disimpan di Git dengan riwayat versi penuh yang tidak dapat diubah diam-diam — setiap perubahan tercatat siapa, kapan, dan alasannya (*audit trail*).
3. **Pulled Automatically (Ditarik Otomatis)**: Software agent (**GitOps Controller** seperti Argo CD / Flux di dalam cluster) secara otomatis menarik (*pull*) deklarasi terbaru dari Git.
4. **Continuously Reconciled (Rekonsiliasi Berkelanjutan)**: Agent terus-menerus membandingkan *desired state* (di Git) vs *live state* (di Cluster). Jika ada **drift** (misal seseorang mengubah manual lewat `kubectl edit`), agent otomatis memperbaikinya (**Self-Healing**)!

---

## 2. Push-Based CI/CD vs Pull-Based GitOps

### Pola Lama: Push-Based CI/CD (CI mendorong ke Cluster)
```text
Developer -> Git -> CI Pipeline (Build + Test + `kubectl apply` / `helm upgrade`) --[Kubeconfig Admin!]--> K8s Cluster
```
- **Kelemahan**: CI server harus menyimpan kredensial admin cluster (`kubeconfig`/token), tidak ada deteksi *drift* setelah pipeline selesai, dan perubahan manual di cluster tidak akan terdeteksi.

### Pola Modern: Pull-Based GitOps (Cluster menarik dari Git)
```text
Developer -> App Repo -> CI (Build & Push Image:v1.2.3) -> Update Image Tag di GitOps Config Repo
                                                                       │
                                              [Pull & Continuous Sync] │
                                                                       ▼
                                                        +-----------------------------+
                                                        | Kubernetes Cluster          |
                                                        |  • Argo CD / Flux Agent     |
                                                        |  • Auto-Sync & Self-Heal    |
                                                        |  • Kredensial tetap di dlm! |
                                                        +-----------------------------+
```
- **Keunggulan**:
  - **Keamanan Lebih Tinggi**: Kredensial admin cluster **tidak pernah keluar** dari cluster ke CI eksternal.
  - **Self-Healing & Anti-Drift**: Perubahan manual liar otomatis dikembalikan ke kondisi Git.
  - **Rollback Instan**: Cukup lakukan `git revert` pada commit bermasalah — seluruh cluster otomatis kembali ke versi stabil!

---

## 3. Struktur Repository GitOps yang Baik

**Best Practice**: Pisahkan **Application Source Repo** (kode Go/Node/Python + CI build image) dari **GitOps Config Repo** (manifest K8s/Helm/Kustomize) agar riwayat commit deployment bersih dan mencegah *infinite CI loop*.

### Struktur GitOps Config Repo (Menggunakan Kustomize Overlays)
```text
gitops-platform-config/
├── clusters/
│   ├── dev/
│   │   └── apps.yaml              # Argo CD App-of-Apps / ApplicationSet untuk Dev
│   └── prod/
│       └── apps.yaml              # Argo CD App-of-Apps / ApplicationSet untuk Prod
└── apps/
    └── payment-api/
        ├── base/                  # Konfigurasi dasar bersama
        │   ├── kustomization.yaml
        │   ├── deployment.yaml
        │   └── service.yaml
        └── overlays/
            ├── dev/
            │   ├── kustomization.yaml  # Tag image dev, 1 replica
            │   └── patch-replicas.yaml
            └── prod/
                ├── kustomization.yaml  # Tag image prod (v1.4.2), 3 replicas, HPA
                └── patch-resources.yaml
```

> **Catatan**: Hindari menggunakan *branch* Git berbeda (`branch dev`, `branch prod`) untuk memisahkan environment karena rawan konflik merge. Gunakan **direktori/overlays terpisah di 1 branch `main`**!

---

## 4. Tool GitOps Populer: Argo CD & Flux CD (dengan Contoh Konfigurasi)

| Aspek | Argo CD | Flux CD |
| :--- | :--- | :--- |
| **Antarmuka Visual (UI)** | **Sangat kaya** (Web UI real-time resource tree, diff, sync, RBAC, SSO) | Berbasis CLI & Kubernetes CRD (UI tersedia via integrasi seperti Headlamp/Capacitor) |
| **Arsitektur** | Centralized control plane (1 Argo CD bisa kelola banyak cluster) | Decentralized / Kubernetes-native toolkit (ringan, modular per controller) |
| **Integrasi Ekosistem** | Argo Rollouts (Canary/Blue-Green), Argo Workflows, ApplicationSet | Flagger (Canary), Native SOPS/KMS decryption, Image Automation Controller |
| **Cocok Untuk** | Tim yang ingin visibilitas UI kuat untuk developer & multi-cluster dashboard | Tim yang menyukai pendekatan murni K8s-native, sangat ringan & komposabel |

### Contoh Manifest `Application` di Argo CD
```yaml
# clusters/prod/payment-api-app.yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: payment-api-prod
  namespace: argocd
  finalizers:
    - resources-finalizer.argocd.argoproj.io # Hapus resource cluster saat App dihapus
spec:
  project: default
  source:
    repoURL: https://github.com/myorg/gitops-platform-config.git
    targetRevision: main
    path: apps/payment-api/overlays/prod
  destination:
    server: https://kubernetes.default.svc
    namespace: payment-prod
  syncPolicy:
    automated:
      prune: true       # Hapus resource di cluster jika file-nya dihapus dari Git
      selfHeal: true    # Kembalikan otomatis jika ada yang mengubah manual via kubectl!
    syncOptions:
      - CreateNamespace=true
    retry:
      limit: 5
      backoff:
        duration: 5s
        factor: 2
        maxDuration: 3m
```

### Contoh `Kustomization` di Flux CD
```yaml
apiVersion: kustomize.toolkit.fluxcd.io/v1
kind: Kustomization
metadata:
  name: payment-api-prod
  namespace: flux-system
spec:
  interval: 5m
  path: ./apps/payment-api/overlays/prod
  prune: true
  sourceRef:
    kind: GitRepository
    name: gitops-config
  targetNamespace: payment-prod
  healthChecks:
    - apiVersion: apps/v1
      kind: Deployment
      name: payment-api
      namespace: payment-prod
```

---

## 5. Mengelola Secret Secara Aman di GitOps

Karena semua manifest berada di Git, **JANGAN PERNAH commit Kubernetes `Secret` (base64 biasa bukan enkripsi!) ke Git!** Gunakan salah satu dari 3 pola aman ini:

1. **External Secrets Operator (ESO — Paling Direkomendasikan di Produksi!)**:
   - Rahasia asli disimpan di **AWS Secrets Manager / GCP Secret Manager / Azure Key Vault / HashiCorp Vault**.
   - Di Git Anda hanya menyimpan manifest `ExternalSecret` (hanya referensi key, **nol nilai rahasia di Git!**). ESO di dalam cluster akan otomatis mengambil nilai asli dan membuat Kubernetes `Secret` secara lokal.
   ```yaml
   apiVersion: external-secrets.io/v1beta1
   kind: ExternalSecret
   metadata:
     name: payment-db-secret
     namespace: payment-prod
   spec:
     refreshInterval: 1h
     secretStoreRef:
       name: aws-secretsmanager
       kind: ClusterSecretStore
     target:
       name: payment-db-secret
     data:
       - secretKey: DB_PASSWORD
         remoteRef:
           key: prod/payment/db
           property: password
   ```
2. **Mozilla SOPS + KMS / Age**: Mengenkripsi *value* YAML di Git (sementara *key* tetap terbaca saat diff PR); didekripsi saat sync oleh Flux (native) atau Argo CD (via plugin KSOPS).
3. **Bitnami Sealed Secrets**: Mengenkripsi secret dengan public key cluster menjadi `SealedSecret` yang aman di-commit ke Git dan hanya bisa didekripsi oleh controller di dalam cluster target.

---

## 6. Use Case Nyata GitOps di Produksi

1. **Multi-Environment Promotion via Pull Request**:
   - CI membangun image `payment-api:1.5.0` → otomatis update `overlays/dev/kustomization.yaml` → Argo CD deploy ke Dev.
   - Setelah lolos QA, dibuat Pull Request menaikkan tag ke `1.5.0` di `overlays/prod/kustomization.yaml` → Peer Review & Approve → Merge → Argo CD otomatis deploy ke Production.
2. **Instant Rollback Tanpa Panik**:
   - Rilis `1.5.0` menyebabkan error rate naik → jalankan `git revert <commit-sha>` + push ke `main` → Argo CD/Flux otomatis mengembalikan seluruh deployment & config ke `1.4.9` dalam hitungan detik.
3. **Disaster Recovery (Rebuild Cluster dari Nol)**:
   - Jika seluruh cluster Kubernetes hancur, buat cluster baru pakai Terraform/OpenTofu, install Argo CD/Flux, arahkan ke GitOps Config Repo → **seluruh puluhan microservice, Ingress, RBAC, dan ConfigMap terbangun kembali 100% identik secara otomatis!**
4. **Progressive Delivery (Canary & Blue-Green)**:
   - Gabungkan Argo CD dengan **Argo Rollouts** (atau Flux + **Flagger**) untuk rollout Canary otomatis berbasis metrik Prometheus/Datadog (otomatis *abort & rollback* jika error rate > 1%).

---

## 7. Cheatsheet CLI `argocd` & `flux`

```bash
# === Argo CD CLI ===
argocd login argocd.company.com --sso               # Login via SSO
argocd app list                                     # Daftar semua aplikasi & status Sync/Health
argocd app get payment-api-prod                     # Detail status, resource tree & kondisi error
argocd app diff payment-api-prod                    # Lihat perbedaan Git vs Live Cluster
argocd app sync payment-api-prod                    # Paksa sync manual
argocd app sync payment-api-prod --prune            # Sync + hapus orphan resources
argocd app history payment-api-prod                 # Lihat riwayat revisi deployment
argocd app rollback payment-api-prod <ID>           # Rollback cepat (matikan auto-sync dulu jika sementara)
argocd app wait payment-api-prod --health           # Tunggu hingga status Healthy (berguna di CI)

# === Flux CD CLI ===
flux check                                          # Cek kesehatan controller & prasyarat cluster
flux get all -A                                     # Lihat seluruh status GitRepository, HelmRelease, Kustomization
flux reconcile source git gitops-config             # Paksa pull terbaru dari Git sekarang juga
flux reconcile kustomization payment-api-prod --with-source
flux suspend kustomization payment-api-prod         # Jeda sementara auto-reconcile (saat debugging darurat)
flux resume kustomization payment-api-prod          # Aktifkan kembali auto-reconcile
flux logs --level=error --all-namespaces            # Cek log error semua Flux controller
```

---

## 8. Troubleshooting Masalah Umum GitOps

| Gejala | Akar Masalah | Solusi |
| :--- | :--- | :--- |
| **Aplikasi terus-menerus `OutOfSync`** padahal baru di-sync | Field dinamis diubah otomatis oleh cluster (misal `spec.replicas` diubah oleh HPA, atau mutating webhook menambahkan anotasi/default field). | Tambahkan aturan **`ignoreDifferences`** di manifest Argo CD `Application` (misal abaikan `/spec/replicas` saat HPA aktif) atau hapus `replicas` dari Deployment YAML. |
| **`SyncFailed`: `immutable field` (misal pada Job / PVC / Selector)** | Mencoba mengubah field K8s yang tidak boleh diubah in-place (seperti `spec.selector` atau Job lama). | Gunakan sync option `Replace=true` atau anotasi `argocd.argoproj.io/sync-options: Force=true,Replace=true` (untuk Job gunakan hook `BeforeHookCreation`). |
| **Resource lama tidak ikut terhapus saat file dihapus dari Git** | Opsi `prune: true` belum diaktifkan (default `false` demi keamanan). | Aktifkan `prune: true` di `syncPolicy.automated` atau jalankan `argocd app sync <app> --prune`. |
| **Aplikasi terjebak di `Progressing` (tidak pernah `Healthy`)** | Pod gagal start (`CrashLoopBackOff`/`ImagePullBackOff`) atau PVC masih `Pending`. | Jalankan `argocd app get <app>` lalu inspeksi pod dengan `kubectl describe pod` & `kubectl logs`. |
| **Perubahan manual darurat lewat `kubectl` langsung ditimpa balik** | Fitur **`selfHeal: true`** bekerja sesuai desain GitOps! | Untuk mitigasi darurat sementara, *disable auto-sync* / `flux suspend`, lalu **segera masukkan perbaikan permanen melalui PR di Git** dan aktifkan kembali auto-sync. |
