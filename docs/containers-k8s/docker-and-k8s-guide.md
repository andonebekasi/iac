# Panduan Lengkap Docker & Kubernetes (K8s): Hubungan, Alur End-to-End, Dockerfile, Docker Compose, Integrasi K8s, Cheatsheet & Troubleshooting

Panduan komprehensif mengenai **Docker** dan hubungannya dengan **Kubernetes (K8s)** — meluruskan perbedaan peran keduanya, alur nyata dari `Dockerfile` hingga berjalan aman di cluster Kubernetes, praktik terbaik *Multi-Stage Build* & *Docker Compose*, matriks perbandingan **Docker vs Compose vs Swarm vs K8s**, **Cheatsheet CLI Docker**, *Container Security Hardening*, serta **Troubleshooting**.

> Untuk pendalaman arsitektur internal K8s, cheatsheet `kubectl`, dan playbook troubleshooting cluster K8s, lihat juga panduan terpisah: [k8s-guide-cheatsheet-troubleshooting.md](./k8s-guide-cheatsheet-troubleshooting.md).

---

## Daftar Isi

1. [Container vs Virtual Machine & Hubungan Docker dengan Kubernetes](#1-container-vs-virtual-machine--hubungan-docker-dengan-kubernetes)
2. [Alur End-to-End: Dari `Dockerfile` hingga Kubernetes Production](#2-alur-end-to-end-dari-dockerfile-hingga-kubernetes-production)
3. [Panduan Praktis Docker: Multi-Stage `Dockerfile` & Docker Compose](#3-panduan-praktis-docker-multi-stage-dockerfile--docker-compose)
4. [Menjalankan Docker Image di Kubernetes (Hardened Manifest)](#4-menjalankan-docker-image-di-kubernetes-hardened-manifest)
5. [Perbandingan: Docker vs Docker Compose vs Docker Swarm vs Kubernetes](#5-perbandingan-docker-vs-docker-compose-vs-docker-swarm-vs-kubernetes)
6. [Cheatsheet Lengkap CLI Docker & Docker Compose](#6-cheatsheet-lengkap-cli-docker--docker-compose)
7. [Keamanan Container (Hardening & VA Image Scanning)](#7-keamanan-container-hardening--va-image-scanning)
8. [Troubleshooting Masalah Umum Docker & Integrasinya ke K8s](#8-troubleshooting-masalah-umum-docker--integrasinya-ke-k8s)

---

## 1. Container vs Virtual Machine & Hubungan Docker dengan Kubernetes

### 1.1. Container vs Virtual Machine (VM)

```text
   [ VIRTUAL MACHINE (VM) ]                     [ CONTAINER (Docker / containerd) ]
+----------+  +----------+                   +----------+  +----------+  +----------+
|  App A   |  |  App B   |                   |  App A   |  |  App B   |  |  App C   |
| Bins/Lib |  | Bins/Lib |                   | Bins/Lib |  | Bins/Lib |  | Bins/Lib |
+----------+  +----------+                   +----------+  +----------+  +----------+
| Guest OS |  | Guest OS |  (GB, boot menit) |     Container Runtime (containerd)   |
+----------+  +----------+                   +--------------------------------------+
|  Hypervisor (KVM/ESXi) |                   |     Host OS Kernel (Linux shared)    |
+------------------------+                   +--------------------------------------+
|    Host OS / Server    |                   |           Server / VM Host           |
+------------------------+                   +--------------------------------------+
```

- **VM**: Membawa *Guest OS* penuh untuk setiap aplikasi (isolasi level hardware, ukuran GB, waktu boot puluhan detik–menit).
- **Container**: Berbagi **Host OS Kernel** dengan isolasi proses menggunakan fitur Linux *Namespaces* & *cgroups* (ukuran MB, startup hitungan milidetik–detik, portabel identik dari laptop ke produksi).

### 1.2. Docker vs Kubernetes: Bukan Pesaing, Melainkan Pasangan!
- **Docker** fokus pada **membangun (*build*), mengemas (*package*), mengirim (*ship*), dan menjalankan container** di 1 mesin (laptop developer atau single server).
- **Kubernetes (K8s)** fokus pada **orkestrasi ratusan–ribuan container lintas banyak server (cluster)**: penjadwalan (*scheduling*), *auto-healing* saat server mati, *auto-scaling* (HPA), *rolling update zero-downtime*, *service discovery*, dan *secret/config management*.

### 1.3. Meluruskan Mitos: "Kubernetes Menghapus Dukungan Docker?"
Sejak K8s v1.24, Kubernetes menghapus **`dockershim`** (lapisan jembatan khusus ke Docker Engine) dan langsung berbicara dengan runtime standar **CRI (Container Runtime Interface)** seperti **`containerd`** atau **`CRI-O`**.
- **Faktanya**: Docker sendiri di balik layar menggunakan `containerd` dan menghasilkan **OCI-compliant Image**.
- Artinya, **seluruh image yang Anda bangun dengan `docker build` tetap 100% kompatibel dan berjalan sempurna di Kubernetes!** Yang berubah hanyalah runtime di dalam Worker Node K8s (memakai `containerd` langsung agar lebih ringan & cepat).

---

## 2. Alur End-to-End: Dari `Dockerfile` hingga Kubernetes Production

```text
1. Developer Code + Dockerfile
        │  (`docker buildx build --platform linux/amd64`)
        ▼
2. OCI Container Image (`registry.company.com/api:1.4.2`)
        │  (`trivy image --severity HIGH,CRITICAL`) -> VA Scan & Sign (`cosign`)
        ▼
3. Container Registry (AWS ECR / GCP Artifact Registry / ACR / GHCR / Harbor)
        │  (Update image tag di GitOps Repo -> Argo CD / Flux / `kubectl apply`)
        ▼
4. Kubernetes Cluster (`kubelet` + `containerd` pull image -> jalankan Pod di Worker Nodes!)
```

---

## 3. Panduan Praktis Docker: Multi-Stage `Dockerfile` & Docker Compose

### 3.1. Contoh `Dockerfile` Production-Ready (Multi-Stage + Non-Root + Ukuran Kecil)

Contoh aplikasi Node.js (pola sama berlaku untuk Go, Python, Java, Rust):

```dockerfile
# ==============================================================================
# Stage 1: Builder (hanya dipakai saat compile/install, TIDAK ikut ke image final!)
# ==============================================================================
FROM node:22-alpine AS builder
WORKDIR /app

# Salin package*.json terlebih dahulu agar layer cache npm ci tetap efektif!
COPY package.json package-lock.json ./
RUN npm ci --omit=dev

COPY . .
RUN npm run build

# ==============================================================================
# Stage 2: Runtime Minimal & Aman (tanpa build tools, jalan sebagai non-root)
# ==============================================================================
FROM node:22-alpine AS runtime
WORKDIR /app

# Buat user non-root (JANGAN jalankan aplikasi sebagai root di container!)
RUN addgroup -S appgroup && adduser -S appuser -G appgroup

COPY --from=builder --chown=appuser:appgroup /app/node_modules ./node_modules
COPY --from=builder --chown=appuser:appgroup /app/dist ./dist
COPY --from=builder --chown=appuser:appgroup /app/package.json ./

USER appuser
EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
  CMD wget -qO- http://127.0.0.1:8080/healthz || exit 1

CMD ["node", "dist/server.js"]
```

**Jangan lupa file `.dockerignore`** (mencegah `node_modules`, `.git`, dan `.env` masuk ke build context!):
```text
.git
.env
.env.*
node_modules
dist
*.log
Dockerfile
compose.yml
```

### 3.2. Contoh Docker Compose (`compose.yml`) untuk Local Development

```yaml
services:
  api:
    build:
      context: .
      dockerfile: Dockerfile
    ports:
      - "8080:8080"
    environment:
      NODE_ENV: development
      DATABASE_URL: postgres://app:secret@db:5432/appdb   # Pakai nama service `db`, BUKAN localhost!
      REDIS_URL: redis://redis:6379
    depends_on:
      db:
        condition: service_healthy
      redis:
        condition: service_started
    networks:
      - app-net

  db:
    image: postgres:16-alpine
    environment:
      POSTGRES_USER: app
      POSTGRES_PASSWORD: secret
      POSTGRES_DB: appdb
    volumes:
      - pg-data:/var/lib/postgresql/data   # Named volume agar data tidak hilang saat `compose down`
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U app -d appdb"]
      interval: 5s
      timeout: 3s
      retries: 5
    networks:
      - app-net

  redis:
    image: redis:7-alpine
    networks:
      - app-net

volumes:
  pg-data:

networks:
  app-net:
    driver: bridge
```

### 3.3. Konsep Storage & Networking di Docker
- **Storage**:
  - **Named Volume** (`pg-data:/var/lib/...`): Dikelola Docker, aman & persisten untuk database lokal.
  - **Bind Mount** (`./src:/app/src`): Memetakan folder laptop langsung ke container (cocok untuk hot-reload development).
  - **`tmpfs`**: Disimpan di RAM (cepat & hilang saat container mati, cocok untuk cache/token sementara).
- **Networking**:
  - **Custom `bridge` network**: Container otomatis bisa saling memanggil menggunakan **nama container/service** via embedded DNS Docker (misal `http://api:8080` atau `db:5432`).

---

## 4. Menjalankan Docker Image di Kubernetes (Hardened Manifest)

Setelah image di-build (`docker build -t registry.company.com/demo-api:1.4.2 .`) dan di-push ke registry, berikut cara men-deploy-nya secara aman di Kubernetes:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: demo-api
  namespace: prod
spec:
  replicas: 3
  selector:
    matchLabels:
      app: demo-api
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxUnavailable: 0 # Zero-downtime: selalu buat pod baru dulu sebelum matikan pod lama
      maxSurge: 1
  template:
    metadata:
      labels:
        app: demo-api
    spec:
      # Opsional: dibutuhkan jika Registry privat tidak memakai IAM/Workload Identity otomatis
      # imagePullSecrets:
      #   - name: regcred
      securityContext:
        runAsNonRoot: true
        runAsUser: 1000
        seccompProfile:
          type: RuntimeDefault
      containers:
        - name: api
          image: registry.company.com/demo-api:1.4.2 # WAJIB pin tag/digest — JANGAN pakai `:latest`!
          imagePullPolicy: IfNotPresent
          ports:
            - containerPort: 8080
          resources:
            requests:
              cpu: "100m"
              memory: "128Mi"
            limits:
              cpu: "500m"
              memory: "256Mi"
          securityContext:
            allowPrivilegeEscalation: false
            readOnlyRootFilesystem: true # Cegah penyerang menulis file berbahaya di dalam container!
            capabilities:
              drop: ["ALL"]
          readinessProbe:
            httpGet:
              path: /healthz
              port: 8080
            initialDelaySeconds: 5
            periodSeconds: 10
          livenessProbe:
            httpGet:
              path: /healthz
              port: 8080
            initialDelaySeconds: 15
            periodSeconds: 20
          volumeMounts:
            - name: tmp
              mountPath: /tmp
      volumes:
        - name: tmp
          emptyDir: {}
---
apiVersion: v1
kind: Service
metadata:
  name: demo-api
  namespace: prod
spec:
  type: ClusterIP
  selector:
    app: demo-api
  ports:
    - port: 80
      targetPort: 8080
```

**Membuat `imagePullSecrets` (jika pakai private registry manual):**
```bash
kubectl create secret docker-registry regcred \
  --docker-server=registry.company.com \
  --docker-username=<user> \
  --docker-password=<token> \
  -n prod
```

---

## 5. Perbandingan: Docker vs Docker Compose vs Docker Swarm vs Kubernetes

| Dimensi | Docker (Single Engine) | Docker Compose | Docker Swarm | Kubernetes (K8s) |
| :--- | :--- | :--- | :--- | :--- |
| **Skala Target** | 1 Container / 1 Host | Multi-Container di 1 Host | Cluster kecil–menengah | Cluster kecil hingga ribuan node |
| **Auto-Healing Lintas Node** | Tidak (hanya `--restart` lokal) | Tidak (hanya di 1 host) | Ya (dasar) | **Sangat kuat** (reschedule, probes, PDB) |
| **Auto-Scaling (CPU/RAM/Custom)** | Tidak | Tidak | Manual (`scale`) | **Native (HPA, VPA, KEDA, Cluster Autoscaler)** |
| **Rolling Update / Canary** | Manual | Recreate lokal | Rolling dasar | **Rolling, Blue-Green, Canary (Argo Rollouts/Istio)** |
| **Kurva Belajar & Kompleksitas** | Sangat mudah | Mudah | Sedang | Tinggi |
| **Kapan Sebaiknya Dipakai?** | Build image, uji cepat 1 service | **Local development** & aplikasi kecil 1 VPS | Tim kecil ingin cluster simpel tanpa overhead K8s | **Produksi microservices, high availability, multi-team & GitOps** |

---

## 6. Cheatsheet Lengkap CLI Docker & Docker Compose

### 6.1. Docker Image & Multi-Arch Build (`buildx`)
```bash
docker build -t myapp:1.0.0 .                              # Build image lokal
# WAJIB jika build di Mac Apple Silicon (ARM64) untuk K8s Linux (AMD64):
docker buildx build --platform linux/amd64,linux/arm64 \
  -t registry.company.com/myapp:1.0.0 --push .

docker images                                              # Daftar image lokal
docker history myapp:1.0.0                                 # Cek ukuran tiap layer image
docker tag myapp:1.0.0 registry.company.com/myapp:1.0.0    # Tag image untuk push
docker push registry.company.com/myapp:1.0.0
docker rmi myapp:1.0.0                                     # Hapus image lokal
```

### 6.2. Container Lifecycle & Debugging
```bash
docker run -d --name web -p 8080:80 --restart unless-stopped nginx:alpine
docker ps -a                                               # Lihat semua container (aktif & berhenti)
docker logs -f --tail 100 web                              # Stream 100 baris log terakhir
docker exec -it web /bin/sh                                # Masuk shell container yang sedang jalan
docker inspect web                                         # Metadata lengkap (IP, env, mounts, exit code)
docker stats                                               # Pantau penggunaan CPU/RAM/Network real-time
docker cp web:/etc/nginx/nginx.conf ./nginx.conf           # Salin file dari/ke container
docker stop web && docker rm web                           # Hentikan & hapus container
```

### 6.3. Docker Compose, Network, Volume, & Cleanup
```bash
docker compose up -d --build                               # Build ulang & jalankan semua service di background
docker compose ps                                          # Status service Compose
docker compose logs -f api                                 # Lihat log service spesifik
docker compose exec api sh                                 # Masuk shell service Compose
docker compose down                                        # Hentikan & hapus container + network (volume aman!)
docker compose down -v                                     # HATI-HATI: ikut menghapus named volumes (data DB hilang!)

docker network ls && docker volume ls
docker system df                                           # Cek penggunaan disk oleh images, containers, volumes, cache
docker system prune -af                                    # Bersihkan semua stopped container, unused images & build cache
```

---

## 7. Keamanan Container (Hardening & VA Image Scanning)

1. **Scan Image Sebelum Push ke Registry / K8s** menggunakan **Trivy (Open-Source)**:
   ```bash
   # Gagalkan CI build jika ada CVE OS/library berstatus HIGH atau CRITICAL
   trivy image --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 myapp:1.0.0
   ```
2. **Aturan Emas Hardening Container**:
   - Selalu gunakan **Base Image Minimal** (`alpine`, `distroless`, `scratch`) untuk memperkecil *attack surface* CVE.
   - **Pin tag versi spesifik atau SHA256 digest** (`node:22.11-alpine` atau `@sha256:...`), **JANGAN pernah pakai `:latest` di produksi**.
   - **Jangan jalankan sebagai `root`**: tambahkan `USER appuser` di `Dockerfile` dan `runAsNonRoot: true` + `drop: ["ALL"]` di Kubernetes.
   - **Jangan masukkan secret di `ENV` atau `ARG` Dockerfile** (secret di `ARG` tetap terekam di `docker history`!). Suntikkan secret saat runtime via Kubernetes Secret / External Secrets Operator.
   - **Sign & Verify Image** menggunakan **Sigstore Cosign** dan enforce di K8s dengan Kyverno / OPA Gatekeeper.

---

## 8. Troubleshooting Masalah Umum Docker & Integrasinya ke K8s

| Masalah | Penyebab | Solusi |
| :--- | :--- | :--- |
| **`exec /app/server: exec format error`** saat deploy ke Kubernetes | Image di-build di laptop **Apple Silicon (`arm64`)**, sedangkan Worker Node K8s berarsitektur **`linux/amd64`**. | Build menggunakan `docker buildx build --platform linux/amd64 -t ... --push .` (atau multi-arch `linux/amd64,linux/arm64`). |
| **Ukuran image membengkak (> 1 GB)** | Compiler, devDependencies, folder `.git`, dan cache apt/npm ikut terbawa ke image akhir. | Terapkan **Multi-Stage Build** + lengkapi **`.dockerignore`** + bersihkan cache dalam 1 layer `RUN` (`rm -rf /var/lib/apt/lists/*`). |
| **Container langsung mati (`Exited (0)`)** | Proses utama dijalankan sebagai background daemon (Docker hanya hidup selama PID 1 berjalan di foreground). | Jalankan proses utama di foreground (misal `nginx -g "daemon off;"` atau `node server.js`). |
| **`Connection refused` ke `localhost` antar-container** | Di dalam container, `localhost` (`127.0.0.1`) merujuk ke container itu sendiri, bukan host atau container database lain! | Di Docker Compose gunakan **nama service** (`db:5432`); di Kubernetes gunakan **nama Service DNS** (`db.prod.svc.cluster.local:5432`); jika aplikasi bind ke `127.0.0.1`, ubah ke `0.0.0.0`. |
| **`Read-only file system` / `Permission denied`** di K8s | `readOnlyRootFilesystem: true` atau `USER appuser` mencegah aplikasi menulis ke `/tmp` atau folder log. | Mount `emptyDir` pada path sementara (`/tmp`, `/var/cache/nginx`) dan pastikan log ditulis ke **`stdout` / `stderr`** (standar 12-Factor App). |
| **Disk server penuh (`no space left on device`)** | Layer image lama, container berhenti, dan build cache menumpuk. | Cek dengan `docker system df`, lalu bersihkan rutin dengan `docker builder prune` dan `docker image prune -a`. |
