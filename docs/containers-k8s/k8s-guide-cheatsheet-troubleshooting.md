# Panduan Lengkap Kubernetes (K8s): Struktur & Arsitektur, Cheatsheet `kubectl` CLI, & Playbook Troubleshooting

Referensi praktis **Kubernetes (K8s)** yang mencakup **arsitektur & struktur objek K8s**, **struktur direktori manifest**, **cheatsheet lengkap perintah `kubectl`**, serta **playbook troubleshooting langkah demi langkah** untuk seluruh error paling sering di produksi.

---

## Daftar Isi

1. [Arsitektur & Struktur Komponen Kubernetes](#1-arsitektur--struktur-komponen-kubernetes)
2. [Hierarki Objek & Resource Utama Kubernetes](#2-hierarki-objek--resource-utama-kubernetes)
3. [Struktur Folder Manifest K8s (Plain YAML, Kustomize, & Helm)](#3-struktur-folder-manifest-k8s-plain-yaml-kustomize--helm)
4. [Cheatsheet Lengkap `kubectl` CLI](#4-cheatsheet-lengkap-kubectl-cli)
5. [Playbook Troubleshooting K8s (60-Second Triage & Kasus Nyata)](#5-playbook-troubleshooting-k8s-60-second-triage--kasus-nyata)

---

## 1. Arsitektur & Struktur Komponen Kubernetes

```text
+-----------------------------------------------------------------------+
|                       CONTROL PLANE (Master)                          |
|  +-----------------+   +-------------+   +-------------------------+  |
|  | kube-apiserver  |<->|    etcd     |   | kube-scheduler          |  |
|  | (Pintu gerbang  |   | (Key-Value  |   | (Pilih node untuk Pod)  |  |
|  |  REST API K8s)  |   |  State DB)  |   +-------------------------+  |
|  +--------+--------+   +-------------+   +-------------------------+  |
|           |                              | kube-controller-manager |  |
|           |                              | (Jaga desired state)    |  |
+-----------|------------------------------+-------------------------+--+
            | (HTTPS / TLS)
     +------+--------------------------------+
     v                                       v
+----------------------------------+   +----------------------------------+
|        WORKER NODE 1             |   |        WORKER NODE 2             |
|  • kubelet (agen pengelola Pod)  |   |  • kubelet                       |
|  • kube-proxy (routing iptables/ |   |  • kube-proxy                    |
|    IPVS untuk Service)           |   |  • containerd / CRI-O            |
|  • containerd / CRI-O (Runtime)  |   |  +----------------------------+  |
|  +----------------------------+  |   |  | Pod B (App + Sidecar)      |  |
|  | Pod A (Container App)      |  |   |  +----------------------------+  |
|  +----------------------------+  |   +----------------------------------+
+----------------------------------+
```

### Peran Tiap Komponen Inti
- **`kube-apiserver`**: Otak komunikasi; seluruh perintah `kubectl`, controller, dan node berbicara lewat REST API ini (autentikasi, otorisasi RBAC, admission webhook).
- **`etcd`**: Database key-value terdistribusi tempat **seluruh state cluster** disimpan (wajib backup rutin & enkripsi at-rest!).
- **`kube-scheduler`**: Memutuskan di Worker Node mana sebuah Pod baru ditempatkan (berdasarkan CPU/RAM *requests*, Affinity, Taints/Tolerations, Topology Spread).
- **`kube-controller-manager`**: Menjalankan loop rekonsiliasi (misal jika 1 Pod mati sementara Deployment minta 3 replica, controller otomatis membuat Pod pengganti).
- **`kubelet`**: Agent di tiap Worker Node yang memastikan container dalam Pod benar-benar berjalan sehat sesuai spesifikasi dari API Server.
- **`kube-proxy` / CNI (Calico, Cilium, Flannel)**: Mengatur jaringan antar-Pod, Service load-balancing, dan **NetworkPolicy**.

---

## 2. Hierarki Objek & Resource Utama Kubernetes

```text
Cluster
 └── Namespace (Isolasi logis: dev, prod, kube-system, monitoring)
      ├── Workloads:
      │    ├── Deployment  ──► ReplicaSet ──► Pod ──► Container(s)   (Stateless web/API)
      │    ├── StatefulSet ──► Pod-0, Pod-1 + PVC unik               (Database, Kafka, Redis)
      │    ├── DaemonSet   ──► 1 Pod di SETIAP Worker Node           (Log agent, Node Exporter)
      │    └── Job / CronJob ──► Pod yang jalan sampai selesai       (Migrasi DB, Batch/Backup)
      ├── Networking:
      │    ├── Service (ClusterIP / NodePort / LoadBalancer)         (IP stabil & load balancing)
      │    ├── Ingress / Gateway API                                 (HTTP/HTTPS routing & TLS)
      │    └── NetworkPolicy                                         (Firewall L3/L4 antar Pod)
      ├── Configuration & Storage:
      │    ├── ConfigMap (konfigurasi non-rahasia) & Secret (data sensitif)
      │    └── PersistentVolumeClaim (PVC) ──► PersistentVolume (PV) / StorageClass
      ├── Scaling & Availability:
      │    ├── HorizontalPodAutoscaler (HPA)                         (Auto-scale jumlah Pod)
      │    └── PodDisruptionBudget (PDB)                             (Jamin min Pod hidup saat drain)
      └── Security & RBAC:
           └── ServiceAccount + Role/ClusterRole + RoleBinding/ClusterRoleBinding
```

---

## 3. Struktur Folder Manifest K8s (Plain YAML, Kustomize, & Helm)

### Pola 1: Kustomize (Native di `kubectl apply -k`, Favorit untuk GitOps)
```text
k8s-app/
├── base/
│   ├── kustomization.yaml    # Daftar semua resource dasar
│   ├── deployment.yaml
│   ├── service.yaml
│   ├── ingress.yaml
│   └── configmap.yaml
└── overlays/
    ├── dev/
    │   ├── kustomization.yaml
    │   └── patch-env.yaml
    └── prod/
        ├── kustomization.yaml
        ├── hpa.yaml
        ├── pdb.yaml
        └── patch-resources.yaml
```
Deploy: `kubectl apply -k overlays/prod/` (Preview dulu: `kubectl kustomize overlays/prod/ | kubectl diff -f -`).

### Pola 2: Helm Chart (Package Manager & Templating untuk Aplikasi Reusable)
```text
my-app-chart/
├── Chart.yaml                # Metadata & versi chart
├── values.yaml               # Nilai konfigurasi default
├── values-prod.yaml          # Override khusus produksi
└── templates/                # Go template manifest K8s
    ├── _helpers.tpl
    ├── deployment.yaml
    ├── service.yaml
    ├── ingress.yaml
    └── hpa.yaml
```
Deploy: `helm upgrade --install my-app ./my-app-chart -n prod --create-namespace -f values-prod.yaml`

---

## 4. Cheatsheet Lengkap `kubectl` CLI

### 4.1. Context, Cluster, & Namespace
```bash
kubectl config get-contexts                           # Lihat daftar cluster/context & mana yang aktif (*)
kubectl config use-context prod-cluster               # Pindah cluster aktif
kubectl config set-context --current --namespace=prod # Set default namespace agar tak perlu ketik `-n prod` terus
kubectl cluster-info                                  # Cek alamat API server & CoreDNS
kubectl get nodes -o wide                             # Cek status, versi, IP, & OS seluruh Worker Nodes
```

### 4.2. Inspeksi & Manajemen Resource (CRUD)
```bash
# Ambil daftar resource (`-A` = semua namespace, `-o wide` = detail IP & Node)
kubectl get pods -A -o wide
kubectl get deploy,rs,svc,ing,pvc -n prod
kubectl get pods -l app=payment-api -n prod           # Filter berdasarkan label
kubectl get pods --field-selector=status.phase!=Running -A  # Cari cepat semua pod bermasalah di seluruh cluster!

# Detail mendalam & Events (WAJIB untuk troubleshooting!)
kubectl describe pod <pod-name> -n prod
kubectl get events -n prod --sort-by='.lastTimestamp' # Urutkan event dari yang paling baru

# Apply, Diff, Delete, & Generator YAML cepat
kubectl diff -f deployment.yaml                       # Preview perubahan sebelum apply (mirip `terraform plan`!)
kubectl apply -f deployment.yaml
kubectl apply -k overlays/prod/                       # Apply direktori Kustomize
kubectl delete -f deployment.yaml

# Generate kerangka YAML tanpa membuat resource di cluster (hemat waktu!)
kubectl create deployment web --image=nginx:1.27 --dry-run=client -o yaml > deploy.yaml
```

### 4.3. Rollout, Scaling, & Restart
```bash
kubectl rollout status deployment/payment-api -n prod # Pantau progres rolling update real-time
kubectl rollout history deployment/payment-api -n prod
kubectl rollout undo deployment/payment-api -n prod   # Rollback ke revisi sebelumnya
kubectl rollout undo deployment/payment-api --to-revision=2 -n prod
kubectl rollout restart deployment/payment-api -n prod # Trigger rolling restart (misal setelah ubah ConfigMap)
kubectl scale deployment/payment-api --replicas=5 -n prod
```

### 4.4. Logs, Exec, Ephemeral Debug, Port-Forward, & Resource Usage
```bash
# Logs
kubectl logs <pod-name> -n prod -f --tail=100         # Stream 100 baris log terakhir
kubectl logs <pod-name> -c <container> -n prod        # Spesifik 1 container (untuk multi-container / sidecar)
kubectl logs <pod-name> -n prod --previous            # WAJIB saat CrashLoopBackOff: lihat log container sebelum mati!
kubectl logs -l app=payment-api -n prod --all-containers=true --tail=50

# Akses Shell & Copy File
kubectl exec -it <pod-name> -n prod -- /bin/sh        # Masuk shell container
kubectl cp prod/<pod-name>:/var/log/app.log ./app.log # Salin file dari Pod ke laptop

# Debug Distroless / Minimal Container (tanpa shell/curl di dalam image!)
kubectl debug -it <pod-name> -n prod --image=nicolaka/netshoot --target=<container-name>

# Port Forwarding untuk pengujian lokal tanpa membuka Ingress/Public IP
kubectl port-forward svc/payment-api 8080:80 -n prod

# Penggunaan CPU & RAM (butuh Metrics Server)
kubectl top nodes
kubectl top pods -n prod --sort-by=memory
```

### 4.5. RBAC, Node Maintenance, & JSONPath Berguna
```bash
# Cek izin RBAC user / ServiceAccount tertentu
kubectl auth can-i create deployments -n prod
kubectl auth can-i get secrets -n prod --as=system:serviceaccount:prod:app-sa

# Maintenance Node (Upgrade / Patch OS tanpa downtime)
kubectl cordon <node-name>                            # Tandai Unschedulable (jangan taruh pod baru)
kubectl drain <node-name> --ignore-daemonsets --delete-emptydir-data # Evict semua pod dengan aman
kubectl uncordon <node-name>                          # Kembalikan node agar bisa menerima pod lagi

# JSONPath cepat: ambil semua image yang berjalan di namespace prod
kubectl get pods -n prod -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.spec.containers[*].image}{"\n"}{end}'
```

---

## 5. Playbook Troubleshooting K8s (60-Second Triage & Kasus Nyata)

### 5.1. Alur Triage Cepat 60 Detik Saat Insiden

```bash
# 1. Cek apakah ada Node yang mati / pressure?
kubectl get nodes

# 2. Cari semua Pod yang tidak Running/Completed di seluruh cluster
kubectl get pods -A --field-selector=status.phase!=Running,status.phase!=Succeeded

# 3. Lihat Events terbaru (sering langsung menunjukkan akar masalah!)
kubectl get events -n <ns> --sort-by='.lastTimestamp' | tail -n 25

# 4. Inspeksi Pod spesifik & log crash sebelumnya
kubectl describe pod <pod> -n <ns>
kubectl logs <pod> -n <ns> --previous
```

---

### 5.2. Katalog Error K8s Paling Sering & Solusinya

#### 1. Pod `Pending` (Tidak Pernah Terjadwal ke Node)
- **Diagnosa**: `kubectl describe pod <pod> -n <ns>` → lihat bagian paling bawah **`Events`**.
- **Penyebab & Solusi**:
  - `Insufficient cpu` / `Insufficient memory`: Resource `requests` Pod lebih besar dari sisa kapasitas node → turunkan `requests`, tambah node/aktifkan Cluster Autoscaler.
  - `node(s) had untolerated taint`: Node punya taint (misal GPU/dedicated node) → tambahkan `tolerations` yang sesuai atau hapus `nodeSelector` yang keliru.
  - `pod has unbound immediate PersistentVolumeClaims`: PVC masih `Pending` → cek `kubectl describe pvc <pvc> -n <ns>`.

#### 2. `ImagePullBackOff` / `ErrImagePull`
- **Diagnosa**: `kubectl describe pod <pod> -n <ns>` (lihat pesan error dari `kubelet`).
- **Penyebab & Solusi**:
  - Typo nama image atau tag tidak ada di registry → perbaiki `spec.containers[].image`.
  - Registry privat butuh autentikasi (`401 Unauthorized` / `denied`) → buat Secret `docker-registry` dan pasang di `spec.imagePullSecrets` (atau konfigurasi IAM Role node untuk ECR/GAR/ACR).
  - Rate limit Docker Hub (`429 Too Many Requests`) → gunakan mirror/private registry internal.

#### 3. `CrashLoopBackOff` (Container Berulang Kali Start lalu Mati)
- **Diagnosa**:
  ```bash
  kubectl describe pod <pod> -n <ns>   # Cek "Last State: Terminated" & "Exit Code" + "Reason"!
  kubectl logs <pod> -n <ns> --previous
  ```
- **Arti Exit Code yang Wajib Hafal**:
  - **Exit Code `137` (`Reason: OOMKilled`)**: Container melebihi batas `resources.limits.memory` dan dibunuh kernel Linux! → **Solusi**: naikkan `limits.memory` atau investigasi *memory leak* aplikasi.
  - **Exit Code `1`**: Error internal aplikasi (misal env var kosong, gagal konek DB, exception). → **Solusi**: baca stack trace di `kubectl logs --previous`.
  - **Exit Code `127` / `126`**: Binary/command di `ENTRYPOINT`/`command` tidak ditemukan atau tidak executable.
  - **Liveness Probe gagal**: Aplikasi butuh waktu startup lebih lama dari `initialDelaySeconds` → gunakan **`startupProbe`** atau perpanjang `initialDelaySeconds` / `failureThreshold`.

#### 4. `CreateContainerConfigError`
- **Penyebab**: Pod mereferensikan `ConfigMap` atau `Secret` (atau key di dalamnya) yang belum ada di namespace tersebut.
- **Solusi**: Cek `kubectl describe pod <pod>` untuk melihat nama ConfigMap/Secret yang hilang, lalu buat resource tersebut di namespace yang sama.

#### 5. Service / Ingress Tidak Bisa Diakses (`502` / `503` / `Connection Refused`)
- **Diagnosa bertahap (dari dalam ke luar)**:
  ```bash
  # 1. Cek apakah Service menemukan Pod? (Jika <none> -> LABEL SELECTOR TIDAK COCOK atau Pod belum Ready!)
  kubectl get endpoints <svc-name> -n <ns>

  # 2. Cek apakah targetPort di Service sama dengan port yang benar-benar di-listen aplikasi (containerPort)
  kubectl describe svc <svc-name> -n <ns>

  # 3. Uji langsung dari dalam cluster memakai pod netshoot sementara!
  kubectl run tmp-net --rm -it --image=nicolaka/netshoot -n <ns> -- /bin/bash
  # Di dalam pod tmp-net:
  #   nslookup <svc-name>.<ns>.svc.cluster.local   (uji CoreDNS)
  #   curl -v http://<svc-name>:<port>/healthz     (uji Service)
  #   curl -v http://<pod-ip>:<containerPort>      (uji langsung ke Pod)
  ```
- **Cek tambahan**: Periksa apakah ada **`NetworkPolicy`** yang memblokir traffic (`kubectl get networkpolicy -n <ns>`) dan cek log Ingress Controller (`kubectl logs -n ingress-nginx -l app.kubernetes.io/component=controller`).

#### 6. Pod `Evicted` atau Node `NotReady`
- **Diagnosa**: `kubectl describe node <node-name>` → periksa bagian **`Conditions`** (`MemoryPressure`, `DiskPressure`, `PIDPressure`, `Ready`).
- **Solusi**:
  - `DiskPressure`: Disk node hampir penuh (biasanya image lama atau log container menumpuk) → bersihkan disk/log, atur `ephemeral-storage` limits, dan hapus pod evicted (`kubectl delete pods --field-selector=status.phase=Failed -A`).
  - `Node NotReady`: Cek status `kubelet` & `containerd` di server node (`systemctl status kubelet`, `journalctl -u kubelet -n 100`).

#### 7. Pod atau Namespace Macet di Status `Terminating`
- **Penyebab**: Biasanya tertahan oleh **`finalizers`** yang controller-nya sudah terhapus atau volume belum terlepas.
- **Solusi**:
  - Untuk Pod macet (pastikan prosesnya memang sudah mati/node hilang):
    `kubectl delete pod <pod> -n <ns> --grace-period=0 --force`
  - Untuk Namespace macet: periksa resource tersisa (`kubectl api-resources --verbs=list --namespaced -o name | xargs -n 1 kubectl get --show-kind --ignore-not-found -n <ns>`), bersihkan finalizer pada resource yang nyangkut terlebih dahulu sebelum menghapus finalizer namespace.

#### 8. PVC `Pending` atau `Multi-Attach Error for Volume`
- **PVC `Pending`**: `kubectl describe pvc <pvc> -n <ns>` — pastikan `storageClassName` valid, CSI Driver berjalan, dan kuota volume cloud mencukupi.
- **`Multi-Attach Error`**: Volume bertipe **`ReadWriteOnce` (RWO)** (seperti AWS EBS / GCP PD) hanya bisa menempel di 1 node sekaligus. Saat rolling update Deployment memakai PVC RWO, Pod baru di node lain gagal mount karena Pod lama belum mati!
- **Solusi**: Gunakan `strategy.type: Recreate` pada Deployment yang memakai RWO PVC, atau pindah ke **StatefulSet** / storage **`ReadWriteMany` (RWX)** seperti AWS EFS / NFS / Azure Files.
