# Script Instalasi Otomatis (`curl` Installer) — IaC, Multi-Cloud CLI & Teleport

Direktori ini berisi **script installer lintas OS** (*cross-platform*) untuk menginstall **versi terbaru yang stabil (*latest stable*)** dari:
- **IaC & Configuration Management**: **Terraform**, **OpenTofu (`tofu`)**, & **Ansible**
- **Multi-Cloud CLI**: **AWS CLI v2 (`aws`)**, **Google Cloud CLI (`gcloud`)**, **Azure CLI (`az`)**, & **Oracle Cloud CLI (`oci`)**
- **Zero-Trust Access (PAM)**: **Teleport Server (Semua Linux)** & **Teleport Agent/CLI (Semua OS)** — baca panduan lengkapnya di [Panduan Lengkap Teleport](../docs/cloud-architecture/teleport-guide.md)

---

## Ringkasan Script di Repositori Ini

| Kategori | Tool | Linux / macOS / BSD / WSL | Windows (PowerShell) | Catatan Teknis |
| :--- | :--- | :--- | :--- | :--- |
| **IaC** | **Terraform** | [`install-terraform.sh`](install-terraform.sh) | [`install-terraform.ps1`](install-terraform.ps1) | Auto-detect OS/Arch + verifikasi `SHA256SUMS` resmi HashiCorp |
| **IaC** | **OpenTofu** (`tofu`) | [`install-opentofu.sh`](install-opentofu.sh) | [`install-opentofu.ps1`](install-opentofu.ps1) | Auto-detect OS/Arch + verifikasi `SHA256SUMS` resmi OpenTofu |
| **Config Mgmt** | **Ansible** | [`install-ansible.sh`](install-ansible.sh) | Gunakan via **WSL2** | Isolasi otomatis (`pipx` / `uv` / `venv`) bebas error PEP 668 |
| **Cloud CLI** | **AWS CLI v2** (`aws`) | [`install-aws-cli.sh`](install-aws-cli.sh) | [`install-aws-cli.ps1`](install-aws-cli.ps1) | Bundle resmi `awscli.amazonaws.com` (`x86_64`/`arm64`, `.pkg`, `.msi`) |
| **Cloud CLI** | **GCP CLI** (`gcloud`) | [`install-gcp-cli.sh`](install-gcp-cli.sh) | [`install-gcp-cli.ps1`](install-gcp-cli.ps1) | Tarball rapid channel resmi + setup non-interaktif + symlink `gcloud`/`gsutil`/`bq` |
| **Cloud CLI** | **Azure CLI** (`az`) | [`install-azure-cli.sh`](install-azure-cli.sh) | [`install-azure-cli.ps1`](install-azure-cli.ps1) | Repo resmi Microsoft (`apt`/`dnf`/`zypper`), Homebrew, atau isolasi `venv`/`pipx` |
| **Cloud CLI** | **OCI CLI** (`oci`) | [`install-oci-cli.sh`](install-oci-cli.sh) | [`install-oci-cli.ps1`](install-oci-cli.ps1) | Installer resmi Oracle (`--accept-all-defaults`), Homebrew, atau isolasi `venv`/`pipx` |
| **Zero-Trust** | **Teleport Server** | [`install-teleport-server.sh`](install-teleport-server.sh) | *Linux Only* | Auto-detect semua Linux (repo resmi `apt`/`dnf`/`yum`/`zypper` atau tarball + SHA256 + `systemd`) |
| **Zero-Trust** | **Teleport Agent & CLI** | [`install-teleport-agent.sh`](install-teleport-agent.sh) | [`install-teleport-agent.ps1`](install-teleport-agent.ps1) | Linux (semua distro), macOS (`tarball`/`pkg`/`brew`), Windows (`tsh`/`tctl`/`tbot` + `windows-auth-setup`) + SHA256 |

---

## 1. Install Cepat via `curl` (Menggunakan Script Repo Ini)

### A. Linux, macOS, WSL & Unix

#### IaC & Configuration Management
```bash
# Terraform (latest stable)
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-terraform.sh | sh

# OpenTofu (latest stable)
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-opentofu.sh | sh

# Ansible (latest stable)
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-ansible.sh | sh
```

#### Multi-Cloud CLI (AWS, GCP, Azure, OCI)
```bash
# AWS CLI v2 (latest)
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-aws-cli.sh | sh

# Google Cloud CLI / gcloud (latest)
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-gcp-cli.sh | sh

# Azure CLI / az (latest)
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-azure-cli.sh | sh

# Oracle Cloud CLI / oci (latest)
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-oci-cli.sh | sh
```

#### Teleport (Zero-Trust Server & Agent — Latest Stable)
```bash
# Teleport Server (Semua distro Linux — Ubuntu/Debian, RHEL/Rocky/Alma/AMZN, SUSE, Alpine, Arch, Fedora, dll.)
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-server.sh | sh

# Teleport Agent & CLI (Linux semua distro, macOS Intel/Apple Silicon, WSL, Git Bash)
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.sh | sh
```

**Install semua Cloud CLI sekaligus (Linux / macOS / WSL):**
```bash
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-aws-cli.sh | sh && \
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-gcp-cli.sh | sh && \
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-azure-cli.sh | sh && \
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-oci-cli.sh | sh
```

### B. Windows (PowerShell / `curl.exe`)

**Menggunakan PowerShell (`irm` / `Invoke-RestMethod`):**
```powershell
# IaC Tools
irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-terraform.ps1 | iex
irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-opentofu.ps1 | iex

# Multi-Cloud CLI (AWS, GCP, Azure, OCI)
irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-aws-cli.ps1 | iex
irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-gcp-cli.ps1 | iex
irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-azure-cli.ps1 | iex
irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-oci-cli.ps1 | iex

# Teleport Agent/CLI Windows (tsh, tctl, tbot — latest + SHA256 verify)
irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.ps1 | iex
```

**Atau menggunakan `curl.exe` bawaan Windows 10/11:**
```powershell
# Contoh untuk AWS CLI (ganti nama file untuk terraform, opentofu, gcp-cli, azure-cli, oci-cli)
curl.exe -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-aws-cli.ps1 -o "$env:TEMP\install-aws-cli.ps1"
powershell -ExecutionPolicy Bypass -File "$env:TEMP\install-aws-cli.ps1"
```

> **Catatan Ansible di Windows**: Ansible secara resmi **tidak mendukung Windows native sebagai Control Node**. Aktifkan **WSL2** (`wsl --install -d Ubuntu`), lalu jalankan perintah `curl` Ansible di dalam terminal Ubuntu WSL:
> ```bash
> curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-ansible.sh | sh
> ```

---

## 2. Opsi Lanjutan & Dry-Run

Semua script `.sh` mendukung flag **`--dry-run`** (untuk melihat OS/arsitektur, metode, versi, dan URL unduhan tanpa menginstall) serta **`--help`**.

### Terraform & OpenTofu
```bash
# Dry-run & pinned version
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-terraform.sh | sh -s -- --dry-run
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-terraform.sh | sh -s -- --version 1.11.4 --install-dir "$HOME/.local/bin"

curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-opentofu.sh | sh -s -- --dry-run
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-opentofu.sh | sh -s -- --version 1.11.5 --install-dir "$HOME/.local/bin"
```

### Ansible
```bash
# Versi minimal (ansible-core) atau sekalian ansible-lint
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-ansible.sh | sh -s -- --package ansible-core
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-ansible.sh | sh -s -- --with-lint
```

### AWS, GCP, Azure, & OCI CLI
```bash
# AWS CLI v2: dry-run atau install non-root ke ~/.local/bin
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-aws-cli.sh | sh -s -- --dry-run
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-aws-cli.sh | sh -s -- --bin-dir "$HOME/.local/bin" --install-dir "$HOME/.local/aws-cli"

# GCP CLI: sekalian install gke-gcloud-auth-plugin & kubectl
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-gcp-cli.sh | sh -s -- --components gke-gcloud-auth-plugin,kubectl

# Azure CLI: paksa metode isolasi venv (tanpa sudo / cocok untuk Alpine & Arch)
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-azure-cli.sh | sh -s -- --method venv

# OCI CLI: paksa metode venv atau pin versi tertentu
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-oci-cli.sh | sh -s -- --method venv
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-oci-cli.sh | sh -s -- --version 3.54.0
```

### Teleport (Server & Agent)
```bash
# Teleport Server: dry-run, paksa tarball + systemd, atau langsung bootstrap /etc/teleport.yaml ACME
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-server.sh | sh -s -- --dry-run
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-server.sh | sh -s -- --method tarball
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-server.sh | sh -s -- \
  --cluster-name teleport.example.com --email admin@example.com

# Teleport Agent (Linux/macOS): dry-run atau install + generate SSH agent /etc/teleport.yaml otomatis
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.sh | sh -s -- --dry-run
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.sh | sh -s -- \
  --proxy teleport.example.com:443 --token "<JOIN_TOKEN>" --labels env=prod,os=linux

# Teleport Agent (macOS): metode .pkg atau Homebrew
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.sh | sh -s -- --method pkg
```

```powershell
# Teleport Windows: install CLI + teleport-windows-auth-setup.exe (untuk Non-AD RDP)
$s = irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.ps1
& ([scriptblock]::Create($s)) -Component all
```

---

## 3. Alternatif: Perintah `curl` Resmi Upstream (Tanpa Wrapper Repo Ini)

### 3.1. Terraform (HashiCorp)
```bash
# Universal Linux & macOS (auto-detect OS/Arch)
OS=$(uname -s | tr '[:upper:]' '[:lower:]')
ARCH=$(uname -m | sed -e 's/x86_64/amd64/' -e 's/aarch64/arm64/')
VER=$(curl -fsSL https://checkpoint-api.hashicorp.com/v1/check/terraform | sed -n 's/.*"current_version":"\([^"]*\)".*/\1/p')
curl -fsSL "https://releases.hashicorp.com/terraform/${VER}/terraform_${VER}_${OS}_${ARCH}.zip" -o /tmp/terraform.zip
unzip -o /tmp/terraform.zip -d /tmp && sudo mv /tmp/terraform /usr/local/bin/terraform && rm -f /tmp/terraform.zip
terraform version
```

### 3.2. OpenTofu (`get.opentofu.org`)
```bash
curl --proto '=https' --tlsv1.2 -fsSL https://get.opentofu.org/install-opentofu.sh -o /tmp/install-opentofu.sh
chmod +x /tmp/install-opentofu.sh
/tmp/install-opentofu.sh --install-method standalone
rm -f /tmp/install-opentofu.sh
tofu version
```

### 3.3. Ansible (via `uv` + `curl`)
```bash
curl -LsSf https://astral.sh/uv/install.sh | sh
~/.local/bin/uv tool install --with-executables-from ansible-core ansible
ansible --version
```

### 3.4. AWS CLI v2 (Resmi AWS)
```bash
# Linux (auto-detect x86_64 / aarch64)
curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-$(uname -m).zip" -o /tmp/awscliv2.zip
unzip -o /tmp/awscliv2.zip -d /tmp && sudo /tmp/aws/install --update && rm -rf /tmp/aws /tmp/awscliv2.zip
aws --version

# macOS (Universal Intel + Apple Silicon)
curl -fsSL "https://awscli.amazonaws.com/AWSCLIV2.pkg" -o /tmp/AWSCLIV2.pkg
sudo installer -pkg /tmp/AWSCLIV2.pkg -target / && rm -f /tmp/AWSCLIV2.pkg
aws --version
```

### 3.5. Google Cloud CLI / `gcloud` (Resmi Google)
```bash
# Linux & macOS (Official curl installer)
curl -fsSL https://sdk.cloud.google.com | bash -s -- --disable-prompts
exec -l "$SHELL"
gcloud version
```

### 3.6. Azure CLI / `az` (Resmi Microsoft)
```bash
# Debian / Ubuntu
curl -fsSL https://aka.ms/InstallAzureCLIDeb | sudo bash
az version

# macOS (Homebrew)
brew update && brew install azure-cli
```

### 3.7. Oracle Cloud CLI / `oci` (Resmi Oracle)
```bash
# Linux & macOS (Non-interaktif)
bash -c "$(curl -fsSL https://raw.githubusercontent.com/oracle/oci-cli/master/scripts/install/install.sh)" -- --accept-all-defaults
oci --version
```

### 3.8. Teleport (Resmi `cdn.teleport.dev`)
```bash
# Linux (auto-resolve latest dari GitHub lalu jalankan installer resmi Teleport)
VER=$(curl -fsSL https://api.github.com/repos/gravitational/teleport/releases/latest | sed -n 's/.*"tag_name": *"v\([^"]*\)".*/\1/p')
curl -fsSL https://cdn.teleport.dev/install.sh | bash -s "${VER}" oss
teleport version
```

---

## 4. Tips Keamanan (*Best Practice*)

Untuk lingkungan produksi atau workstation perusahaan, disarankan mengunduh & memeriksa isi script terlebih dahulu sebelum mengeksekusinya:

```bash
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-aws-cli.sh -o install-aws-cli.sh
less install-aws-cli.sh
sh install-aws-cli.sh
```
