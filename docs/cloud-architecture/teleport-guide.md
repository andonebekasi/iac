# Panduan Lengkap Teleport: Instalasi Server & Agent (Semua OS), Konfigurasi Linux/Windows/K8s/DB/App, CLI Cheatsheet, & Troubleshooting

Panduan komprehensif implementasi **[Teleport](https://goteleport.com/)** (*Identity-Native Infrastructure Access Platform*) untuk menggantikan VPN, bastion host manual, static SSH key, kubeconfig statis, password database, dan RDP terbuka dengan **sertifikat berumur pendek (*short-lived certificates*)**, **RBAC terpusat**, **Just-in-Time (JIT) Access Request**, serta **audit log & session recording**.

---

## Daftar Isi

1. [Arsitektur Teleport, Port Jaringan, & Matriks Dukungan OS](#1-arsitektur-teleport-port-jaringan--matriks-dukungan-os)
2. [Instalasi Teleport Server (Semua Distro Linux — Versi Latest)](#2-instalasi-teleport-server-semua-distro-linux--versi-latest)
3. [Instalasi Teleport Agent & CLI (Semua OS — Versi Latest)](#3-instalasi-teleport-agent--cli-semua-os--versi-latest)
4. [Konfigurasi Teleport Server (`/etc/teleport.yaml`)](#4-konfigurasi-teleport-server-etcteleportyaml)
5. [Konfigurasi Teleport Agent: Linux, Windows, macOS, K8s, DB, App, & Machine ID](#5-konfigurasi-teleport-agent-linux-windows-macos-k8s-db-app--machine-id)
   - [5.1. Linux SSH Agent (Static Token & Auto-Join Cloud)](#51-linux-ssh-agent-static-token--auto-join-cloud)
   - [5.2. Windows Target (3 Metode: Non-AD RDP, Active Directory RDP, & OpenSSH)](#52-windows-target-3-metode-non-ad-rdp-active-directory-rdp--openssh)
   - [5.3. macOS SSH Agent (`launchd`) & Client](#53-macos-ssh-agent-launchd--client)
   - [5.4. Kubernetes Agent (`kubernetes_service` & Helm)](#54-kubernetes-agent-kubernetes_service--helm)
   - [5.5. Database Access Agent (`db_service`)](#55-database-access-agent-db_service)
   - [5.6. Application Access Agent (`app_service`)](#56-application-access-agent-app_service)
   - [5.7. Machine ID (`tbot`) untuk CI/CD & Ansible](#57-machine-id-tbot-untuk-cicd--ansible)
   - [5.8. Contoh RBAC Role & Just-in-Time Access Request](#58-contoh-rbac-role--just-in-time-access-request)
6. [Cheatsheet Command Line (`tsh`, `tctl`, `teleport`, `tbot`)](#6-cheatsheet-command-line-tsh-tctl-teleport-tbot)
7. [Troubleshooting Playbook (Server, Agent, Linux, & Windows)](#7-troubleshooting-playbook-server-agent-linux--windows)
8. [Best Practice Keamanan & Upgrade Produksi](#8-best-practice-keamanan--upgrade-produksi)

---

## 1. Arsitektur Teleport, Port Jaringan, & Matriks Dukungan OS

### 1.1. Diagram Arsitektur Zero-Trust Teleport

```text
  [ Engineer / Admin ]                    [ CI/CD / Automation ]
  - Web Browser / Teleport Connect        - tbot (Machine ID)
  - CLI: tsh (Linux / macOS / Windows)
                 |
                 |  HTTPS / TLS Multiplexed (TCP :443)
                 v
+-------------------------------------------------------------------+
|                   TELEPORT CLUSTER (LINUX SERVER)                 |
|  +-----------------------------+   +---------------------------+  |
|  |       Proxy Service         |-->|       Auth Service        |  |
|  | - Web UI & Reverse Tunnel   |   | - Internal CA (SSH/X.509) |  |
|  | - TLS Routing (:443)        |   | - RBAC, MFA, SSO (OIDC)   |  |
|  +--------------+--------------+   | - Audit Log & Recordings  |  |
+-----------------|------------------+---------------------------+--+
                  ^
                  |  Outbound Reverse Tunnel (Agent dial-out ke Proxy :443)
                  |  * Tidak perlu buka port inbound 22/3389/5432 di VPC privat! *
   +--------------+------------------+------------------+------------------+
   |                                 |                  |                  |
   v                                 v                  v                  v
+------------------+      +---------------------+  +-----------+  +------------------+
| Linux SSH Agent  |      | Linux Agent Bridge  |  | K8s Agent |  | DB & App Agent   |
| (ssh_service)    |      | (windows_desktop_   |  | (Helm /   |  | (db_service,     |
| Ubuntu/RHEL/     |      |  service)           |  |  kube)    |  |  app_service)    |
| Alpine/Arch/etc. |      +----------+----------+  +-----+-----+  +--------+---------+
+------------------+                 |                   |                 |
                                     | RDP :3389         v                 v
                                     | (+ LDAPS :636) [K8s API]     [Postgres/MySQL/
                                     v                               Grafana/WebApp]
                          +---------------------+
                          | Windows Server / PC |
                          | - AD Domain Joined  |
                          | - Non-AD Local User |
                          |   (auth-setup.exe)  |
                          | - atau OpenSSH CA   |
                          +---------------------+
```

### 1.2. Matriks Port Jaringan

Dengan **TLS Routing Multiplexing** (default di Teleport modern), semua trafik klien dan reverse tunnel agent bisa lewat **1 port tunggal (`443`)**:

| Port | Protokol | Arah | Fungsi | Wajib Dibuka Publik? |
| :--- | :--- | :--- | :--- | :--- |
| **`443`** | TCP (HTTPS/TLS) | Inbound ke Proxy | Web UI, `tsh`, SSH/K8s/DB/App/RDP proxy, & **Reverse Tunnel** agent | **Ya** (atau via Load Balancer / VPN internal) |
| **`80`** | TCP (HTTP) | Inbound ke Proxy | Hanya untuk HTTP-01 ACME Let's Encrypt otomatis | Opsional (jika pakai ACME) |
| **`3025`** | TCP (gRPC/TLS) | Internal Proxy/Agent → Auth | Komunikasi ke Auth Server (hanya jika tidak lewat Proxy) | **Tidak** (internal saja) |
| **`3022`** | TCP (SSH) | Internal Proxy → SSH Node | SSH langsung (tidak dibutuhkan jika node pakai reverse tunnel `proxy_server:`) | **Tidak** |
| **`3389`** | TCP (RDP) | Linux Desktop Agent → Windows | Koneksi RDP dari Linux `windows_desktop_service` ke target Windows | **Tidak** (internal LAN/VPC saja) |
| **`636`** | TCP (LDAPS) | Linux Desktop Agent → Domain Controller | Discovery & auth Active Directory (khusus skenario AD) | **Tidak** (internal LAN/VPC saja) |
| **`88`** | TCP/UDP (Kerberos) | Linux Desktop Agent → Domain Controller | Autentikasi Kerberos smart-card virtual (khusus skenario AD) | **Tidak** (internal LAN/VPC saja) |

### 1.3. Matriks Dukungan OS (Server vs Agent vs Client)

| Sistem Operasi | Teleport Server (Auth/Proxy) | Teleport Agent Daemon (`teleport`) | Client CLI (`tsh`, `tctl`, `tbot`) | Catatan Penting |
| :--- | :---: | :---: | :---: | :--- |
| **Linux (Semua Distro)** (`amd64`, `arm64`, `386`, `arm`) | **Ya (Penuh)** | **Ya (Penuh)** | **Ya (Penuh)** | Mendukung semua service: Auth, Proxy, SSH, K8s, DB, App, Windows Desktop Bridge, Discovery |
| **macOS** (Intel `amd64` & Apple Silicon `arm64`) | Tidak disarankan produksi | **Ya** (SSH/App/DB/K8s) | **Ya (Penuh)** | Mendukung `tsh`/`tctl`/`tbot`, Teleport Connect GUI, serta `teleport` agent via `launchd` |
| **Windows 10/11 & Windows Server** (`amd64`, ARM64 via emulasi x64) | **Tidak didukung native** | **Bridge via Linux** + `teleport-windows-auth-setup.exe` / OpenSSH CA | **Ya (Penuh)** | Daemon `windows_desktop_service` berjalan di Linux dan terhubung ke Windows via RDP/LDAPS; Windows menjalankan CLI (`tsh`/`tctl`/`tbot`), Teleport Connect GUI, `teleport-windows-auth-setup.exe` (Non-AD), atau OpenSSH Server CA |
| **Kubernetes / Container** | **Ya** (Helm `teleport-cluster`) | **Ya** (Helm `teleport-kube-agent`) | **Ya** | Cocok untuk HA cluster & enrollment otomatis pod/cluster K8s |

---

## 2. Instalasi Teleport Server (Semua Distro Linux — Versi Latest)

### 2.1. Prasyarat Server Linux

1. **OS Linux 64-bit** (`amd64`/`arm64`) — Ubuntu, Debian, RHEL, Rocky, AlmaLinux, CentOS, Amazon Linux, openSUSE, SLES, Alpine, Arch, Fedora, Gentoo, atau distro Linux lainnya.
2. **DNS Record** mengarah ke IP publik / Load Balancer server Teleport:
   - `teleport.example.com` → `A` record ke IP server
   - `*.teleport.example.com` → `A` / `CNAME` record (wajib jika menggunakan **Application Access**)
3. **Sinkronisasi Waktu (NTP/Chrony)** aktif (wajib untuk validasi sertifikat X.509/SSH).
4. **Spesifikasi Minimal**: 2 vCPU, 2–4 GB RAM (produksi HA disarankan ≥ 4 vCPU, 8 GB RAM, disk SSD untuk audit/recording).

### 2.2. Install Cepat via `curl` (Script Repo Ini — Auto-Detect Semua Linux)

Script [`scripts/install-teleport-server.sh`](../../scripts/install-teleport-server.sh) otomatis mendeteksi **versi stabil terbaru (*latest stable*)**, arsitektur CPU (`amd64`/`arm64`/`386`/`arm`), dan distro Linux:
- Di **Ubuntu/Debian/Kali/Mint/Pop/RHEL/Rocky/Alma/CentOS/Amazon Linux/openSUSE/SLES**: otomatis menggunakan repo resmi Teleport (`apt`/`dnf`/`yum`/`zypper`).
- Di **Alpine/Arch/Fedora/Gentoo/NixOS/minimal Linux/container** (atau jika memaksa `--method tarball`): otomatis mengunduh tarball resmi `cdn.teleport.dev`, **verifikasi checksum SHA256**, install binary ke `/usr/local/bin`, dan membuat unit `systemd` `/etc/systemd/system/teleport.service`.

```bash
# Install Teleport Server (latest stable, OSS, auto-detect distro & arsitektur)
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-server.sh | sh
```

**Opsi lanjutan yang sering dipakai:**

```bash
# Dry-run: cek OS/distro, versi latest, metode, dan URL tanpa menginstall
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-server.sh | sh -s -- --dry-run

# Paksa instalasi universal tarball + SHA256 verify + systemd (cocok untuk semua Linux / offline mirror / non-apt)
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-server.sh | sh -s -- --method tarball

# Install versi tertentu atau edisi Enterprise
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-server.sh | sh -s -- --version 18.11.10 --edition oss
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-server.sh | sh -s -- --edition enterprise

# Install SEKALIGUS bootstrap /etc/teleport.yaml dengan Let's Encrypt ACME otomatis
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-server.sh | sh -s -- \
  --cluster-name teleport.example.com \
  --email admin@example.com
```

### 2.3. Alternatif Upstream Resmi Teleport (Linux)

```bash
# Script resmi cdn.teleport.dev (harus menentukan nomor versi secara eksplisit)
TELEPORT_VER=$(curl -fsSL https://api.github.com/repos/gravitational/teleport/releases/latest | sed -n 's/.*"tag_name": *"v\([^"]*\)".*/\1/p')
curl -fsSL https://cdn.teleport.dev/install.sh | bash -s "${TELEPORT_VER}" oss
```

---

## 3. Instalasi Teleport Agent & CLI (Semua OS — Versi Latest)

### 3.1. Linux (Semua Distro & WSL) & macOS (Intel / Apple Silicon)

Gunakan [`scripts/install-teleport-agent.sh`](../../scripts/install-teleport-agent.sh):

```bash
# Auto-detect OS (Linux semua distro / macOS / WSL / Git Bash) & install versi latest stable
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.sh | sh
```

**Contoh penggunaan lanjutan (Linux & macOS):**

```bash
# Dry-run (cek versi latest & URL unduhan tanpa install)
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.sh | sh -s -- --dry-run

# Linux: Install + langsung generate /etc/teleport.yaml SSH Agent untuk join ke cluster
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.sh | sh -s -- \
  --proxy teleport.example.com:443 \
  --token "<JOIN_TOKEN_DARI_TCTL>" \
  --nodename web-prod-01 \
  --labels env=prod,role=web

# Linux non-systemd (Alpine / Docker container / non-root)
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.sh | sh -s -- \
  --method tarball --no-systemd --install-dir "$HOME/.local/bin"

# macOS: pilih metode .pkg resmi Apple-notarized atau Homebrew
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.sh | sh -s -- --method pkg
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.sh | sh -s -- --method brew
```

### 3.2. Windows (PowerShell / `curl.exe`)

Gunakan [`scripts/install-teleport-agent.ps1`](../../scripts/install-teleport-agent.ps1):

```powershell
# 1) Install Teleport Client CLI (tsh.exe, tctl.exe, tbot.exe) — versi latest + SHA256 verify + auto PATH
irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.ps1 | iex

# 2) Install CLI + teleport-windows-auth-setup.exe (untuk mendaftarkan Windows Non-AD ke Teleport RDP)
$script = irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.ps1
& ([scriptblock]::Create($script)) -Component all

# 3) Hanya download teleport-windows-auth-setup.exe (di target Windows Server Non-AD)
curl.exe -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.ps1 -o "$env:TEMP\install-teleport-agent.ps1"
powershell -ExecutionPolicy Bypass -File "$env:TEMP\install-teleport-agent.ps1" -Component auth-setup -InstallDir "C:\Program Files\Teleport" -SystemPath
```

> **Teleport Connect (GUI Desktop App untuk Windows/macOS/Linux)**: Untuk pengguna non-CLI yang menginginkan aplikasi GUI desktop, unduh **Teleport Connect** di [goteleport.com/download](https://goteleport.com/download/) atau via Homebrew di macOS (`brew install --cask teleport-connect`).

### 3.3. Kubernetes Agent (Helm Chart Resmi)

```bash
helm repo add teleport https://charts.releases.teleport.dev
helm repo update
helm upgrade --install teleport-agent teleport/teleport-kube-agent \
  --namespace teleport-agent --create-namespace \
  --set roles="kube\,app\,db" \
  --set authToken="<JOIN_TOKEN>" \
  --set proxyAddr="teleport.example.com:443" \
  --set kubeClusterName="prod-eks-01"
```

---

## 4. Konfigurasi Teleport Server (`/etc/teleport.yaml`)

### 4.1. Generate Cepat (Standalone Single-Node + Let's Encrypt ACME)

```bash
sudo teleport configure -o /etc/teleport.yaml \
  --cluster-name=teleport.example.com \
  --public-addr=teleport.example.com:443 \
  --acme \
  --acme-email=admin@example.com
```

### 4.2. Contoh `/etc/teleport.yaml` Lengkap (Server dengan Custom TLS atau ACME)

```yaml
version: v3
teleport:
  nodename: teleport-server-01
  data_dir: /var/lib/teleport
  log:
    output: stderr
    severity: INFO
    format:
      output: text

auth_service:
  enabled: "yes"
  listen_addr: 0.0.0.0:3025
  cluster_name: teleport.example.com
  proxy_listener_mode: multiplex        # Multiplex semua protokol ke port 443
  authentication:
    type: local
    second_factor: on                   # Wajibkan MFA (OTP / WebAuthn)

ssh_service:
  enabled: "yes"
  labels:
    env: prod
    role: teleport-server

proxy_service:
  enabled: "yes"
  web_listen_addr: 0.0.0.0:443
  public_addr: teleport.example.com:443
  # Opsi A: Otomatis Let's Encrypt ACME (butuh port 443/80 dapat diakses dari internet)
  acme:
    enabled: "yes"
    email: admin@example.com
  # Opsi B: Gunakan sertifikat TLS sendiri (hapus blok acme di atas, uncomment blok https_keypairs)
  # https_keypairs:
  #   - key_file: /etc/teleport/certs/privkey.pem
  #     cert_file: /etc/teleport/certs/fullchain.pem
```

> **Catatan High Availability (HA) Produksi**: Untuk cluster produksi HA, pisahkan Auth & Proxy di belakang Network Load Balancer (L4 TCP passthrough untuk `:443`), lalu konfigurasikan backend eksternal di `teleport.storage` menggunakan **PostgreSQL**, **AWS DynamoDB + S3**, **GCP Firestore + GCS**, atau **etcd** agar state cluster & session recording tidak tersimpan di disk lokal.

### 4.3. Menjalankan Server & Membuat Admin Pertama

```bash
# Validasi sintaks konfigurasi (dry test)
sudo teleport configure --test /etc/teleport.yaml 2>/dev/null || sudo teleport start --config=/etc/teleport.yaml --diag-addr=127.0.0.1:3000 --test-config 2>/dev/null || true

# Aktifkan & jalankan service systemd
sudo systemctl enable --now teleport
sudo systemctl status teleport

# Buat user admin pertama (akan menghasilkan URL registrasi password + MFA)
sudo tctl users add admin \
  --roles=editor,access,auditor \
  --logins=root,ubuntu,ec2-user,admin
```

Buka URL yang tercetak di terminal pada browser untuk set password dan mendaftarkan MFA (Google Authenticator / YubiKey / Passkey).

---

## 5. Konfigurasi Teleport Agent: Linux, Windows, macOS, K8s, DB, App, & Machine ID

### Langkah Awal Wajib: Buat Join Token di Teleport Server

Sebelum mengonfigurasi agent apa pun, buat token dari Teleport Server (atau via `tctl` jarak jauh):

```bash
# Token untuk Linux/macOS SSH Node (berlaku 1 jam)
sudo tctl tokens add --type=node --ttl=1h

# Token gabungan untuk Agent multi-role (SSH + App + DB + Kube + Windows Desktop)
sudo tctl tokens add --type=node,app,db,kube,windowsdesktop --ttl=1h

# Lihat CA Pin SHA256 cluster (disarankan untuk mencegah MITM saat join via Auth langsung)
sudo tctl status | grep "CA pin"
```

---

### 5.1. Linux SSH Agent (Static Token & Auto-Join Cloud)

#### A. Konfigurasi `/etc/teleport.yaml` (Linux SSH Agent Standar)

```yaml
version: v3
teleport:
  nodename: app-server-01
  data_dir: /var/lib/teleport
  proxy_server: teleport.example.com:443   # Reverse tunnel outbound melalui HTTPS :443!
  join_params:
    token_name: "<JOIN_TOKEN>"
    method: token
  log:
    output: stderr
    severity: INFO
    format:
      output: text

auth_service:
  enabled: "no"

proxy_service:
  enabled: "no"

ssh_service:
  enabled: "yes"
  labels:
    env: prod
    os: linux
    tier: backend
  commands:                                # Dynamic labels (di-refresh berkala)
    - name: kernel
      command: [uname, -r]
      period: 1h0m0s
    - name: uptime
      command: [uptime, -p]
      period: 5m0s
  enhanced_recording:                      # Opsional: eBPF session recording (kernel >= 5.8)
    enabled: false
```

Jalankan agent di Linux:

```bash
sudo chmod 600 /etc/teleport.yaml
sudo systemctl enable --now teleport
sudo journalctl -u teleport -f
```

> **Tip Keamanan**: Setelah agent berhasil join untuk pertama kali, identitas sertifikat disimpan di `/var/lib/teleport`. Anda dapat menggunakan token sekali pakai/TTL pendek, atau menggunakan **Auto-Join tanpa static token** di cloud!

#### B. Auto-Join Tanpa Static Token (AWS IAM / GCP / Azure)

Di server Teleport, buat token IAM (`aws-join-token.yaml`) lalu `tctl create -f aws-join-token.yaml`:

```yaml
kind: token
version: v2
metadata:
  name: aws-ec2-prod-token
spec:
  roles: [Node, App, Db]
  join_method: iam
  allow:
    - aws_account: "123456789012"
      aws_arn: "arn:aws:iam::123456789012:role/teleport-node-role"
```

Di `/etc/teleport.yaml` EC2 agent, cukup ganti `join_params`:

```yaml
teleport:
  proxy_server: teleport.example.com:443
  join_params:
    token_name: "aws-ec2-prod-token"
    method: iam
```

*(Untuk GCP gunakan `method: gcp`, untuk Azure VM gunakan `method: azure`.)*

---

### 5.2. Windows Target (3 Metode: Non-AD RDP, Active Directory RDP, & OpenSSH)

Karena daemon `teleport` tidak berjalan native sebagai service di Windows, Teleport menyediakan **3 cara resmi** untuk mengakses mesin Windows secara Zero-Trust:

| Skenario | Kapan Dipakai? | Akses yang Didapat | Komponen yang Diinstall |
| :--- | :--- | :--- | :--- |
| **A. Non-AD Windows Desktop Access** | Windows Server / PC standalone / workgroup / cloud VM (tanpa Active Directory) | **RDP (GUI)** di browser + recording | `teleport-windows-auth-setup.exe` di Windows + `windows_desktop_service` di 1 Linux Agent |
| **B. Active Directory (AD) Desktop Access** | Windows fleet yang tergabung dalam Domain AD | **RDP (GUI)** auto-discovery seluruh PC/Server AD + recording | Trust Teleport CA di AD GPO + `windows_desktop_service` di Linux Agent |
| **C. Windows OpenSSH (Agentless)** | Butuh akses terminal **SSH/PowerShell** ke Windows Server tanpa RDP | **SSH (`tsh ssh`)** via OpenSSH Windows | OpenSSH Server bawaan Windows + Teleport User CA di `sshd_config` |

---

#### Skenario A: Non-AD Windows Desktop Access (Local Users — Tanpa Active Directory)

**Langkah 1 — Export Teleport User CA (di Teleport Server):**

```bash
sudo tctl auth export --type=windows > teleport-user-ca.cer
```

Salin file `teleport-user-ca.cer` ke mesin Windows target (misalnya ke `C:\Temp\teleport-user-ca.cer`).

**Langkah 2 — Install Auth Package di Windows Target (PowerShell sebagai Administrator):**

```powershell
# 1. Pastikan RDP aktif & firewall izinkan port 3389 dari IP Linux Teleport Agent
Set-ItemProperty -Path 'HKLM:\System\CurrentControlSet\Control\Terminal Server' -Name "fDenyTSConnections" -Value 0
Enable-NetFirewallRule -DisplayGroup "Remote Desktop"

# 2. Download teleport-windows-auth-setup.exe versi latest via script repo ini
curl.exe -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.ps1 -o "$env:TEMP\install-teleport-agent.ps1"
powershell -ExecutionPolicy Bypass -File "$env:TEMP\install-teleport-agent.ps1" -Component auth-setup -InstallDir "C:\Program Files\Teleport" -SystemPath

# 3. Install Teleport Windows Auth Package + import User CA (flag -r otomatis reboot Windows)
& "C:\Program Files\Teleport\teleport-windows-auth-setup.exe" install --cert="C:\Temp\teleport-user-ca.cer" -r
```

> **Penting**: Mesin Windows **wajib di-reboot** setelah `teleport-windows-auth-setup.exe install` agar paket autentikasi lokal LSA/Smart Card aktif.

**Langkah 3 — Konfigurasi `windows_desktop_service` di Linux Agent (`/etc/teleport.yaml`):**

Buat token di Teleport Server: `sudo tctl tokens add --type=windowsdesktop --ttl=1h`. Lalu konfigurasi 1 host Linux yang dapat menjangkau port `3389` Windows target:

```yaml
version: v3
teleport:
  nodename: win-bridge-linux-01
  data_dir: /var/lib/teleport
  proxy_server: teleport.example.com:443
  join_params:
    token_name: "<WINDOWS_DESKTOP_JOIN_TOKEN>"
    method: token

auth_service:
  enabled: "no"
proxy_service:
  enabled: "no"
ssh_service:
  enabled: "no"

windows_desktop_service:
  enabled: "yes"
  listen_addr: "0.0.0.0:3028"
  non_ad_hosts:
    - "10.10.20.15:3389"
  # Atau gunakan static_hosts agar nama & label bisa dikustomisasi rapi:
  static_hosts:
    - name: win-server-prod-01
      addr: "10.10.20.15:3389"
      ad: false
      labels:
        env: prod
        os: windows-2022
    - name: win-jump-02
      addr: "10.10.20.16:3389"
      ad: false
      labels:
        env: staging
        os: windows-11
```

Restart agent Linux: `sudo systemctl enable --now teleport`. Sekarang mesin Windows muncul di **Teleport Web UI → Resources → Desktops**!

---

#### Skenario B: Active Directory (AD) Windows Desktop Access

**Langkah 1 — Konfigurasi di Active Directory Domain Controller (PowerShell Admin):**

1. Pastikan **LDAPS (port 636)** aktif di Domain Controller.
2. Buat Service Account AD khusus Teleport (misal `svc-teleport`), lalu export Teleport CA dari Teleport Server:
   ```bash
   sudo tctl auth export --type=windows > teleport.cer
   ```
3. Publikasikan sertifikat Teleport CA ke **NTAuthCertificates** & **Trusted Root** lewat Group Policy (GPO) di DC:
   ```powershell
   certutil -dspublish -f teleport.cer NTAuthCA
   certutil -dspublish -f teleport.cer RootCA
   gpupdate /force
   ```
4. Buat **Keytab** atau gunakan SID service account `svc-teleport` sesuai panduan [Teleport AD Desktop Access](https://goteleport.com/docs/enroll-resources/desktop-access/active-directory/).

**Langkah 2 — Konfigurasi `windows_desktop_service` AD di Linux Agent (`/etc/teleport.yaml`):**

```yaml
version: v3
teleport:
  nodename: ad-desktop-bridge-01
  data_dir: /var/lib/teleport
  proxy_server: teleport.example.com:443
  join_params:
    token_name: "<WINDOWS_DESKTOP_JOIN_TOKEN>"
    method: token

auth_service:
  enabled: "no"
proxy_service:
  enabled: "no"
ssh_service:
  enabled: "no"

windows_desktop_service:
  enabled: "yes"
  listen_addr: "0.0.0.0:3028"
  ldap:
    addr: "dc01.corp.example.com:636"
    domain: "corp.example.com"
    username: "CORP\\svc-teleport"
    sid: "S-1-5-21-1234567890-1234567890-1234567890-1105"
    # der_ca_file: /etc/teleport/ad-ca.der   # Opsional jika AD pakai internal CA
  discovery:
    base_dn: "OU=Servers,DC=corp,DC=example,DC=com"
    filters:
      - "(objectClass=computer)"
      - "(!(userAccountControl:1.2.840.113556.1.4.803:=2))"  # Abaikan komputer disabled
    label_attributes:
      - "operatingSystem"
      - "location"
  labels:
    env: prod
    ad_domain: corp
```

---

#### Skenario C: Windows Server SSH Access (OpenSSH Agentless Mode)

Cocok jika Anda ingin melakukan `tsh ssh Administrator@win-ssh-01` ke Windows Server menggunakan OpenSSH bawaan Windows:

**Langkah 1 — Export User CA & Sign Host Key (di Teleport Server):**

```bash
# Export Teleport User CA (OpenSSH format)
sudo tctl auth export --type=user | sed 's/cert-authority //' > teleport-user-ca.pub

# Buat Host Certificate untuk Windows Server
sudo tctl auth sign --host=win-ssh-01,10.10.20.15 --format=openssh --out=win-host
# Menghasilkan: win-host (private key) dan win-host-cert.pub (host certificate)
```

**Langkah 2 — Install & Konfigurasi OpenSSH di Windows Server (PowerShell Admin):**

```powershell
# 1. Install OpenSSH Server bawaan Windows
Add-WindowsCapability -Online -Name OpenSSH.Server~~~~0.0.1.0
Start-Service sshd
Set-Service -Name sshd -StartupType Automatic

# 2. Salin teleport-user-ca.pub, win-host, dan win-host-cert.pub ke C:\ProgramData\ssh\
# Pastikan permission private key ketat (hanya SYSTEM & Administrators)
icacls "C:\ProgramData\ssh\win-host" /inheritance:r /grant "SYSTEM:F" /grant "Administrators:F"
```

Tambahkan baris berikut ke `C:\ProgramData\ssh\sshd_config`:

```text
TrustedUserCAKeys C:/ProgramData/ssh/teleport-user-ca.pub
HostKey C:/ProgramData/ssh/win-host
HostCertificate C:/ProgramData/ssh/win-host-cert.pub
```

Restart `sshd`: `Restart-Service sshd`.

**Langkah 3 — Daftarkan Node OpenSSH di Teleport Server:**

Simpan sebagai `win-openssh-node.yaml`, lalu jalankan `sudo tctl create -f win-openssh-node.yaml`:

```yaml
kind: node
version: v2
metadata:
  name: win-ssh-01
  labels:
    env: prod
    os: windows-openssh
spec:
  hostname: win-ssh-01
  addr: "10.10.20.15:22"
  sub_kind: openssh
```

---

### 5.3. macOS SSH Agent (`launchd`) & Client

Di macOS, setelah menjalankan `install-teleport-agent.sh`, Anda dapat menggunakannya sebagai:
1. **Client Workstation (`tsh`)**: langsung jalankan `tsh login --proxy=teleport.example.com --user=admin`.
2. **macOS SSH Agent (Mac Mini CI/CD build node, dll.)**: buat `/etc/teleport.yaml` (sama seperti Linux SSH Agent) dan pasang service `launchd` di `/Library/LaunchDaemons/com.goteleport.teleport.plist`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>com.goteleport.teleport</string>
  <key>ProgramArguments</key>
  <array>
    <string>/usr/local/bin/teleport</string>
    <string>start</string>
    <string>--config=/etc/teleport.yaml</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
  <key>StandardOutPath</key>
  <string>/var/log/teleport.log</string>
  <key>StandardErrorPath</key>
  <string>/var/log/teleport.err.log</string>
</dict>
</plist>
```

Aktifkan di macOS:

```bash
sudo launchctl bootstrap system /Library/LaunchDaemons/com.goteleport.teleport.plist
sudo launchctl list | grep teleport
```

---

### 5.4. Kubernetes Agent (`kubernetes_service` & Helm)

**Opsi A — Helm Chart (Direkomendasikan untuk EKS/GKE/AKS/On-Prem K8s):**

```bash
# 1. Buat token Kube di Teleport Server
sudo tctl tokens add --type=kube --ttl=1h

# 2. Deploy teleport-kube-agent di dalam cluster target
helm repo add teleport https://charts.releases.teleport.dev && helm repo update
helm upgrade --install teleport-agent teleport/teleport-kube-agent \
  --namespace teleport-agent --create-namespace \
  --set roles=kube \
  --set authToken="<KUBE_JOIN_TOKEN>" \
  --set proxyAddr="teleport.example.com:443" \
  --set kubeClusterName="prod-k8s-jakarta" \
  --set labels.env=prod
```

**Opsi B — Standalone Linux Host dengan `kubeconfig` (`/etc/teleport.yaml`):**

```yaml
kubernetes_service:
  enabled: "yes"
  kubeconfig_file: /etc/teleport/kubeconfig
  labels:
    env: prod
```

---

### 5.5. Database Access Agent (`db_service`)

Agent Linux dapat mem-proxy koneksi PostgreSQL, MySQL/MariaDB, MongoDB, Redis, SQL Server, AWS RDS/Aurora, GCP Cloud SQL, dll.:

```yaml
version: v3
teleport:
  nodename: db-agent-prod-01
  data_dir: /var/lib/teleport
  proxy_server: teleport.example.com:443
  join_params:
    token_name: "<DB_JOIN_TOKEN>"
    method: token

auth_service: { enabled: "no" }
proxy_service: { enabled: "no" }
ssh_service: { enabled: "no" }

db_service:
  enabled: "yes"
  databases:
    - name: "prod-postgres"
      description: "Production PostgreSQL"
      protocol: "postgres"
      uri: "postgres-internal.prod.svc:5432"
      static_labels:
        env: prod
        engine: postgres
    - name: "prod-mysql-rds"
      description: "AWS RDS MySQL"
      protocol: "mysql"
      uri: "mydb.xxxxxx.ap-southeast-1.rds.amazonaws.com:3306"
      aws:
        region: "ap-southeast-1"
      static_labels:
        env: prod
        cloud: aws
```

---

### 5.6. Application Access Agent (`app_service`)

Ekspos dashboard internal (Grafana, Argo CD, Jenkins, Prometheus, Kibana) secara aman tanpa VPN & tanpa membuka port publik:

```yaml
app_service:
  enabled: "yes"
  apps:
    - name: "grafana-prod"
      description: "Internal Grafana Monitoring"
      uri: "http://127.0.0.1:3000"
      public_addr: "grafana-prod.teleport.example.com"
      labels:
        env: prod
        team: sre
    - name: "argocd"
      uri: "https://argocd-server.argocd.svc:443"
      insecure_skip_verify: true
      labels:
        env: prod
```

---

### 5.7. Machine ID (`tbot`) untuk CI/CD & Ansible

Gunakan `tbot` agar pipeline GitHub Actions / GitLab CI / Jenkins / Ansible dapat melakukan SSH atau akses K8s/DB dengan **short-lived cert otomatis (tanpa static SSH key!)**:

```bash
# 1. Di Teleport Server: buat bot & dapatkan join token
sudo tctl bots add ci-ansible-bot --roles=access --logins=ubuntu

# 2. Di Control Node / CI Runner: buat /etc/tbot.yaml
```

```yaml
version: v2
onboarding:
  join_method: token
  token: "<BOT_JOIN_TOKEN>"
storage:
  type: directory
  path: /var/lib/teleport/bot
proxy_server: teleport.example.com:443
outputs:
  - type: ssh-client
    destination:
      type: directory
      path: /opt/machine-id
```

```bash
# Jalankan tbot (mode one-shot di CI atau daemon)
tbot start -c /etc/tbot.yaml --oneshot

# Pakai langsung dengan ssh / Ansible!
ssh -F /opt/machine-id/ssh_config ubuntu@app-server-01
```

---

### 5.8. Contoh RBAC Role & Just-in-Time Access Request

Simpan sebagai `dev-role.yaml` lalu jalankan `sudo tctl create -f dev-role.yaml`:

```yaml
kind: role
version: v7
metadata:
  name: dev-engineer
spec:
  options:
    max_session_ttl: 8h
    require_session_mfa: true
    desktop_clipboard: true
    record_session:
      desktop: true
      default: best_effort
  allow:
    logins: ["ubuntu", "deploy"]
    node_labels:
      env: ["dev", "staging"]
    kubernetes_labels:
      env: ["dev", "staging"]
    kubernetes_groups: ["view"]
    db_labels:
      env: ["dev", "staging"]
    db_names: ["*"]
    db_users: ["readonly"]
    windows_desktop_labels:
      env: ["dev", "staging"]
    windows_desktop_logins: ["Administrator", "devuser"]
    app_labels:
      env: ["dev", "staging"]
    # Izinkan request akses sementara (JIT) ke role 'prod-sre'
    request:
      roles: ["prod-sre"]
      thresholds:
        - approve: 1
          deny: 1
  deny:
    logins: ["root"]
```

---

## 6. Cheatsheet Command Line (`tsh`, `tctl`, `teleport`, `tbot`)

### 6.1. `tsh` — Client CLI (Linux, macOS, Windows)

| Kategori | Perintah | Fungsi |
| :--- | :--- | :--- |
| **Auth & Session** | `tsh login --proxy=teleport.example.com --user=admin` | Login ke cluster Teleport (dapat short-lived cert) |
| | `tsh status` | Cek status login, role aktif, masa berlaku sertifikat, cluster |
| | `tsh logout` | Logout & hapus sertifikat lokal |
| | `tsh clusters` | Daftar cluster utama & leaf clusters (trusted clusters) |
| **SSH & File** | `tsh ls` | Daftar semua Linux/macOS/OpenSSH node yang dapat diakses |
| | `tsh ls env=prod,tier=backend` | Filter node berdasarkan label |
| | `tsh ssh ubuntu@app-server-01` | Buka sesi SSH ke node |
| | `tsh ssh --port-forward=8080:localhost:80 ubuntu@app-server-01` | SSH local port forwarding |
| | `tsh scp ./app.tar.gz ubuntu@app-server-01:/tmp/` | Upload file ke node via Teleport |
| | `tsh scp -r ubuntu@app-server-01:/var/log/nginx ./logs/` | Download direktori dari node |
| | `tsh join <SESSION_ID>` | Join live ke sesi SSH rekan tim (pair debugging / mentoring) |
| | `tsh play <SESSION_ID>` | Putar ulang rekaman sesi SSH di terminal |
| | `tsh config >> ~/.ssh/config` | Generate OpenSSH config agar `ssh`/`rsync`/`ansible` biasa bisa lewat Teleport |
| **Kubernetes** | `tsh kube ls` | Daftar cluster Kubernetes terdaftar |
| | `tsh kube login prod-k8s-jakarta` | Update `~/.kube/config` dengan short-lived cert & pindah context |
| | `tsh kube sessions` | Daftar sesi `kubectl exec` aktif |
| **Database** | `tsh db ls` | Daftar database terdaftar |
| | `tsh db login prod-postgres --db-user=readonly --db-name=appdb` | Ambil sertifikat akses DB |
| | `tsh db connect prod-postgres` | Buka klien DB langsung (`psql`/`mysql`/`mongosh`/`redis-cli`) |
| | `tsh proxy db --tunnel prod-postgres --port=5432` | Buka tunnel lokal `localhost:5432` untuk DBeaver / DataGrip / pgAdmin |
| **Web Apps** | `tsh apps ls` | Daftar aplikasi web internal |
| | `tsh apps login grafana-prod` | Ambil sertifikat akses aplikasi |
| | `tsh proxy app grafana-prod --port=8443` | Proxy aplikasi lokal di `http://localhost:8443` |
| **Access Request** | `tsh request ls` | Lihat daftar Just-in-Time Access Request |
| | `tsh request create --roles=prod-sre --reason="Incident #1234"` | Ajukan permintaan elevasi akses sementara |
| | `tsh request review --approve --reason="OK" <REQ_ID>` | Approve access request dari CLI |
| | `tsh login --request-id=<REQ_ID>` | Aktifkan role yang sudah di-approve |
| **Debug** | `tsh -d ssh ubuntu@app-server-01` | Jalankan SSH dengan debug log verbose |

### 6.2. `tctl` — Admin CLI (Dijalankan di Auth Server atau Remote via `tsh`)

| Kategori | Perintah | Fungsi |
| :--- | :--- | :--- |
| **Cluster Status** | `sudo tctl status` | Cek status Auth, versi cluster, **CA pin**, & masa berlaku lisensi/CA |
| | `sudo tctl nodes ls` | Daftar semua SSH node yang terhubung |
| | `sudo tctl get nodes --format=yaml` | Export seluruh detail node dalam YAML |
| | `sudo tctl top` | Monitor real-time metrik CPU/RAM/goroutines/sesi Teleport Server |
| **Join Tokens** | `sudo tctl tokens add --type=node --ttl=1h` | Buat token join untuk Linux/macOS SSH Agent |
| | `sudo tctl tokens add --type=node,app,db,kube,windowsdesktop --ttl=1h` | Buat token multi-service agent |
| | `sudo tctl tokens ls` | Lihat semua token aktif |
| | `sudo tctl tokens rm <TOKEN>` | Hapus/cabut token sebelum kedaluwarsa |
| **Users & Roles** | `sudo tctl users add budi --roles=dev-engineer --logins=ubuntu` | Buat user baru & cetak link invite |
| | `sudo tctl users ls` | Daftar semua user |
| | `sudo tctl users reset budi` | Reset password & MFA user (menghasilkan link baru) |
| | `sudo tctl users rm budi` | Hapus user |
| | `sudo tctl get roles` | Daftar semua RBAC roles |
| | `sudo tctl create -f role.yaml` | Terapkan/update resource (role, token, github/oidc connector, node) |
| **Incident Lock** | `sudo tctl lock --user=budi --ttl=24h --message="Compromised laptop"` | **Blokir instan** semua sesi & sertifikat aktif milik user `budi`! |
| | `sudo tctl lock --node=<NODE_ID> --message="Investigating"` | Kunci akses ke node tertentu secara instan |
| | `sudo tctl get locks` / `sudo tctl rm lock/<LOCK_ID>` | Lihat / cabut lock |
| **CA & Certs** | `sudo tctl auth export --type=windows > teleport.cer` | Export CA untuk Windows Desktop Access (AD & Non-AD) |
| | `sudo tctl auth export --type=user` | Export User CA untuk OpenSSH agentless |
| | `sudo tctl auth rotate --type=user --grace-period=48h` | Rotasi User CA secara zero-downtime |
| **Audit & Sesi** | `sudo tctl sso test <AUTH_CONNECTOR.yaml>` | Uji konfigurasi SSO OIDC/SAML/GitHub |
| | `sudo tctl rm node/<NODE_UUID>` | Hapus record node mati/stale dari inventory |

### 6.3. `teleport` & `tbot` — Daemon & Service CLI

```bash
# Cek versi binary yang terinstall
teleport version && tsh version && tctl version && tbot version

# Jalankan Teleport di foreground dengan debug verbose (untuk troubleshooting)
sudo systemctl stop teleport
sudo teleport start --config=/etc/teleport.yaml -d

# Reload konfigurasi tanpa memutus sesi aktif (SIGHUP)
sudo systemctl reload teleport

# Cek log systemd secara real-time (filter error/warn)
sudo journalctl -u teleport -f
sudo journalctl -u teleport --since "30 minutes ago" -p warning

# Machine ID (tbot): test konfigurasi & jalankan sekali
tbot start -c /etc/tbot.yaml --oneshot --debug
```

---

## 7. Troubleshooting Playbook (Server, Agent, Linux, & Windows)

### 7.1. Tabel Diagnosa Cepat

| Gejala / Error | Penyebab Paling Umum | Solusi Cepat |
| :--- | :--- | :--- |
| `invalid token` / `token not found` saat agent join | Token TTL sudah habis atau salah copy, atau agent masih memakai identity lama di `/var/lib/teleport` | Buat token baru (`tctl tokens add`), cek `join_params.token_name`, jika clone VM hapus `/var/lib/teleport/*` lalu restart |
| `x509: certificate signed by unknown authority` | Proxy memakai self-signed cert / internal CA yang belum dipercaya OS agent | Import root CA ke OS trust store (`update-ca-certificates` / `update-ca-trust`) atau perbaiki chain TLS (`fullchain.pem`) di Proxy |
| `x509: certificate has expired or is not yet valid` | **Clock skew** (jam server/agent/laptop meleset > beberapa menit) | Sinkronkan NTP: `sudo timedatectl set-ntp true` atau `sudo chronyc makestep` |
| `access denied to user ...` / `principal not allowed` | Role Teleport tidak mengizinkan OS login tersebut (misal `root`) atau user Linux belum ada di server target | Cek `tsh status` → pastikan `Logins:` mencakup OS user, tambahkan di `spec.allow.logins` role, atau aktifkan `host_user_creation` |
| ACME Let's Encrypt gagal (`acme/autocert: missing certificate`) | Port `443`/`80` tertutup firewall/Security Group, DNS belum mengarah ke server, atau rate limit Let's Encrypt | Pastikan DNS `A` record benar & port `443`+`80` terbuka dari internet; cek log `journalctl -u teleport | grep -i acme` |
| Agent online lalu terus-menerus `disconnect / reconnect` | Versi Teleport Agent **lebih tinggi** dari Server, atau idle timeout Load Balancer terlalu pendek (< 60 detik), atau duplikat `host_uuid` (VM hasil clone!) | Pastikan versi Server ≥ Agent (maks selisih 1 major version); hapus `/var/lib/teleport/host_uuid` pada VM hasil clone; naikkan LB idle timeout ≥ 300s |
| Windows Non-AD RDP error `certificate / smart card logon failed` | Mesin Windows belum reboot setelah `teleport-windows-auth-setup.exe install`, atau CA cert di Windows berbeda dengan cluster sekarang | Jalankan ulang `teleport-windows-auth-setup.exe install --cert=teleport.cer -r` (reboot wajib) dan verifikasi `certutil -store Root` |
| Windows AD RDP error `KDC_ERR_C_PRINCIPAL_UNKNOWN` / `LDAP dial error` | Port `636` (LDAPS) atau `88` (Kerberos) terblokir, `sid` service account salah, atau GPO `NTAuthCA` belum tersebar ke DC/Target | Cek konektivitas `nc -zv dc01.corp.example.com 636 88`, jalankan `gpupdate /force` di DC & Windows target, cek Event Viewer (`Microsoft-Windows-Kerberos-Key-Distribution-Center/Operational`) |
| `too many open files` di Teleport Server/Agent | Batas file descriptor (`ulimit -n`) terlalu kecil (default 1024) | Pastikan `LimitNOFILE=524288` ada di `/etc/systemd/system/teleport.service`, lalu `systemctl daemon-reload && systemctl restart teleport` |

---

### 7.2. Playbook Detail Kasus Paling Sering Terjadi

#### Kasus 1: VM Hasil Clone Menimpa Node Lain di Teleport UI

**Gejala**: Anda clone VM Linux yang sudah terinstall Teleport, lalu di UI hanya 1 node yang muncul atau statusnya berkedip-kedip online/offline.

**Penyebab**: File `/var/lib/teleport/host_uuid` dan sertifikat identitas di `/var/lib/teleport/proc` ikut ter-clone sehingga 2 mesin memakai UUID identik!

**Solusi**:
```bash
sudo systemctl stop teleport
sudo rm -rf /var/lib/teleport/*
# Pastikan nodename di /etc/teleport.yaml unik & join_params memiliki token valid
sudo systemctl start teleport
```

#### Kasus 2: Cek Konektivitas Jaringan dari Agent ke Teleport Server

```bash
# 1. Uji TCP & TLS handshake ke Proxy :443
curl -v https://teleport.example.com:443/webapi/ping

# Output sehat harus mengembalikan JSON berisi cluster_name & server_version:
# {"cluster_name":"teleport.example.com","server_version":"18.11.10",...}

# 2. Uji resolusi DNS wildcard (khusus Application Access)
dig +short teleport.example.com
dig +short test-app.teleport.example.com
```

#### Kasus 3: Troubleshooting Windows Desktop Access (AD & Non-AD)

Jalankan pengecekan berikut di **Linux Bridge Agent (`windows_desktop_service`)**:

```bash
# 1. Pastikan port RDP 3389 ke Windows target terbuka
nc -zv 10.10.20.15 3389

# 2. (Khusus AD) Pastikan LDAPS 636 & Kerberos 88 ke Domain Controller terbuka
nc -zv dc01.corp.example.com 636
nc -zv dc01.corp.example.com 88

# 3. Lihat log debug khusus desktop service
sudo journalctl -u teleport -f | grep -iE 'desktop|rdp|ldap|krb|windows'
```

Di **Windows Target (PowerShell Admin)**:
```powershell
# Cek service RDP & port listening 3389
Get-Service TermService
Test-NetConnection -ComputerName localhost -Port 3389

# Cek apakah Teleport CA sudah terpasang di certificate store Windows
Get-ChildItem Cert:\LocalMachine\Root | Where-Object { $_.Subject -like "*teleport*" }

# (Non-AD) Cek status paket autentikasi Teleport Windows
& "C:\Program Files\Teleport\teleport-windows-auth-setup.exe" --help
```

#### Kasus 4: Version Compatibility Skew (Aturan Upgrade Teleport)

Teleport menerapkan aturan kompatibilitas versi yang ketat:
- **Auth & Proxy Server** harus selalu memiliki versi **lebih tinggi atau sama** dengan semua Agent & `tsh`.
- Agent & `tsh` hanya didukung maksimal **1 major version di bawah** Auth Server (misal Server `v18.x` mendukung Agent `v18.x` dan `v17.x`, **bukan** `v16.x`).
- **Urutan Upgrade Wajib**: `Auth Service` → `Proxy Service` → `Agents (Linux/K8s/DB/App/Windows Bridge)` → `Client CLI (tsh)`.

---

## 8. Best Practice Keamanan & Upgrade Produksi

1. **Tutup Semua Port Inbound Administratif**: Setelah Teleport Agent aktif via `proxy_server:` (reverse tunnel), tutup port **22 (SSH)**, **3389 (RDP)**, dan **5432/3306 (DB)** dari publik maupun lintas VPC yang tidak perlu.
2. **Wajibkan MFA & SSO**: Aktifkan `second_factor: on` (WebAuthn/Hardware Security Key atau TOTP) dan integrasikan dengan IdP perusahaan (Okta, Microsoft Entra ID, Google Workspace, GitHub, Keycloak) via OIDC/SAML.
3. **Terapkan Prinsip Least Privilege + JIT Access**: Jangan berikan akses `prod` permanen ke developer. Berikan role `dev/staging` secara default dan gunakan **Access Requests** (approval via Slack/Teams/PagerDuty/CLI) untuk akses produksi berdurasi 1–4 jam.
4. **Aktifkan Session Recording & Audit Log Offloading**: Simpan rekaman sesi & audit event ke storage terpisah (S3/GCS/SIEM) agar tidak dapat dimodifikasi oleh attacker yang mengompromikan node.
5. **Gunakan `tctl lock` dalam Playbook Incident Response**: Jika laptop engineer hilang atau akun terindikasi bocor, jalankan `tctl lock --user=<user>` untuk memutus seluruh sesi aktif dan membatalkan sertifikat sebelum TTL-nya berakhir.
6. **Gunakan Auto-Join (IAM/GCP/Azure/GitHub) daripada Static Token**: Hindari menaruh static join token di AMI/Golden Image atau repo Git.
7. **Backup Rutin State & CA**: Backup direktori `/var/lib/teleport` (atau snapshot backend database HA) secara terenkripsi sebelum melakukan upgrade major version.
