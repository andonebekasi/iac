# IaC, Cloud Architecture, DevOps & Kubernetes Knowledge Base

Koleksi panduan lengkap, cheatsheet, blueprint arsitektur, dan template siap pakai (*samples*) untuk **Infrastructure as Code (IaC)**, **Multi-Cloud Architecture**, **DevSecOps / SecOps**, **Docker & Kubernetes**, serta **GitOps & Software Deployments** dalam Bahasa Indonesia.

**Navigasi Cepat:** [Instalasi Cepat (`curl`)](#instalasi-cepat-via-curl-semua-os) · [IaC](#1-infrastructure-as-code-iac--configuration-management-docsiac) · [Containers & K8s](#2-containers-kubernetes--security-docscontainers-k8s) · [Git, GitOps & Deployment](#3-git-gitops--software-deployments-docsdevops-gitops) · [Cloud Architecture & DevSecOps](#4-cloud-architecture-multi-cloud--security-docscloud-architecture) · [Matriks Skill DevSecOps](#matriks-skill-devsecops-ringkasan-cepat) · [Sample Templates](#sample-templates-samples)

---

## Struktur Repositori

```text
.
├── README.md
├── .gitignore
├── docs/
│   ├── iac/                      # Terraform, OpenTofu, CloudFormation, Azure Bicep, Ansible
│   ├── containers-k8s/           # Docker, Kubernetes CLI & Troubleshooting, K8s Security Topology
│   ├── devops-gitops/            # Git CLI, GitOps (Argo CD & Flux), Software Deployments
│   └── cloud-architecture/       # Multi-Cloud Services, Landing Zone, DevSecOps/SecOps, DevSecOps Skills, Cloud Architect
├── scripts/                      # Installer lintas OS via curl (IaC, Multi-Cloud CLI, & Teleport latest stable)
│   ├── README.md
│   ├── install-terraform.{sh,ps1}  # Terraform latest stable (Linux, macOS, BSD, Windows)
│   ├── install-opentofu.{sh,ps1}   # OpenTofu latest stable (Linux, macOS, BSD, Windows)
│   ├── install-ansible.sh          # Ansible latest stable (Linux, macOS, FreeBSD, WSL)
│   ├── install-aws-cli.{sh,ps1}    # AWS CLI v2 latest (Linux, macOS, WSL, Windows)
│   ├── install-gcp-cli.{sh,ps1}    # Google Cloud CLI / gcloud latest (Linux, macOS, WSL, Windows)
│   ├── install-azure-cli.{sh,ps1}  # Azure CLI / az latest (Linux, macOS, WSL, Windows)
│   ├── install-oci-cli.{sh,ps1}    # Oracle Cloud CLI / oci latest (Linux, macOS, WSL, Windows)
│   ├── install-teleport-server.sh  # Teleport Server latest stable (semua distro Linux)
│   └── install-teleport-agent.{sh,ps1} # Teleport Agent & CLI latest stable (Linux, macOS, Windows, WSL)
└── samples/                      # Template IaC & Configuration Management siap pakai (Terraform, CloudFormation, & Ansible)
    ├── README.md
    ├── aws/                      # Terraform AWS (VPC + EC2 + IAM + OIDC)
    ├── gcp/                      # Terraform GCP (VPC + Cloud NAT + VM + IAM + WIF)
    ├── azure/                    # Terraform Azure (RG + VNet + NSG + VM + Managed Identity + RBAC)
    ├── aws-cloudformation/       # AWS CloudFormation Nested Stacks (Network, IAM, Compute)
    └── ansible/                  # Ansible Modular (OS Hardening, Nginx Reverse Proxy, Vault, Dynamic Inventory, & Patching)
```

---

## Instalasi Cepat via `curl` (Semua OS)

Repositori ini menyediakan script installer otomatis (*auto-detect* OS & arsitektur + verifikasi **SHA256** untuk binary IaC & Teleport) di folder [`scripts/`](scripts/) untuk menginstall **versi terbaru yang stabil (*latest stable*)** bagi **Terraform, OpenTofu, Ansible, AWS CLI v2, GCP CLI (`gcloud`), Azure CLI (`az`), OCI CLI (`oci`), serta Teleport (Server semua Linux & Agent semua OS)**. Lihat opsi lanjutan (`--version`, `--dry-run`, `--install-dir`, `--components`, `--proxy`/`--token`, & alternatif upstream) di [scripts/README.md](scripts/README.md).

### Linux, macOS, BSD, WSL & Unix

```bash
# IaC & Configuration Management
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-terraform.sh | sh
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-opentofu.sh | sh
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-ansible.sh | sh

# Multi-Cloud CLI (AWS, GCP, Azure, OCI)
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-aws-cli.sh | sh
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-gcp-cli.sh | sh
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-azure-cli.sh | sh
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-oci-cli.sh | sh

# Zero-Trust Access: Teleport Server (semua Linux) & Teleport Agent/CLI (Linux, macOS, WSL)
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-server.sh | sh
curl -fsSL https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.sh | sh
```

### Windows (PowerShell)

```powershell
# IaC Tools (untuk Ansible di Windows gunakan WSL2 + install-ansible.sh)
irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-terraform.ps1 | iex
irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-opentofu.ps1 | iex

# Multi-Cloud CLI (AWS, GCP, Azure, OCI)
irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-aws-cli.ps1 | iex
irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-gcp-cli.ps1 | iex
irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-azure-cli.ps1 | iex
irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-oci-cli.ps1 | iex

# Zero-Trust Access: Teleport Windows CLI (tsh, tctl, tbot) & Non-AD Auth Setup (-Component all)
irm https://raw.githubusercontent.com/andonebekasi/iac/main/scripts/install-teleport-agent.ps1 | iex
```

---

## Daftar Panduan (`docs/`)

### 1. Infrastructure as Code (IaC) & Configuration Management (`docs/iac/`)

| Dokumen | Ringkasan |
| :--- | :--- |
| [Panduan Lengkap Terraform](docs/iac/terraform-guide.md) | Konsep dasar, CLI, Remote State di berbagai cloud, implementasi multi-cloud & on-prem, CI/CD, cheatsheet, & troubleshooting. |
| [Terraform Cheatsheet, Versi & Edisi](docs/iac/terraform-cheatsheet-versions-editions.md) | Referensi cepat perintah CLI Terraform, sejarah versi, serta perbandingan Community vs HCP Terraform vs Enterprise. |
| [Keamanan Terraform & VA Check (DevSecOps IaC)](docs/iac/terraform-security-va-guide.md) | Shift-Left Security: Trivy, Checkov, TFLint, OPA/Conftest, Gitleaks, KICS vs Snyk IaC, serta integrasi CI/CD & pre-commit. |
| [Panduan Lengkap OpenTofu](docs/iac/opentofu-guide.md) | Fitur eksklusif OpenTofu (State Encryption, Early Evaluation, Provider `for_each`, `-exclude`), migrasi dari Terraform, & CLI cheatsheet. |
| [Panduan Lengkap AWS CloudFormation](docs/iac/aws-cloudformation-guide.md) | Template YAML, Intrinsic Functions, Change Sets, Nested Stacks, StackSets, Drift Detection, `cfn-lint`/`cfn-guard`, & AWS CLI cheatsheet. |
| [Panduan Lengkap Azure Bicep](docs/iac/azure-bicep-guide.md) | Sintaks Bicep, Modules, Deployment Stacks, CLI cheatsheet (`az bicep`/`az deployment`/`az stack`), CI/CD, & perbandingan IaC. |
| [Panduan Lengkap Ansible](docs/iac/ansible-guide.md) | Configuration Management, Roles, Playbook + Ansible Vault, integrasi Terraform + Ansible, perbandingan tools, & troubleshooting. |

### 2. Containers, Kubernetes & Security (`docs/containers-k8s/`)

| Dokumen | Ringkasan |
| :--- | :--- |
| [Panduan Lengkap Docker & Kubernetes](docs/containers-k8s/docker-and-k8s-guide.md) | Hubungan Docker & K8s, alur end-to-end dari Dockerfile ke cluster K8s, Multi-Stage Build, Docker Compose, security hardening, & cheatsheet. |
| [Panduan K8s, `kubectl` Cheatsheet & Troubleshooting](docs/containers-k8s/k8s-guide-cheatsheet-troubleshooting.md) | Arsitektur & struktur manifest Kubernetes, cheatsheet lengkap `kubectl`, dan playbook troubleshooting error produksi. |
| [Arsitektur & Topologi Keamanan Kubernetes](docs/containers-k8s/k8s-security-architecture-topology.md) | Zero-Trust design untuk Edge/WAF, FE, BE, QA, Redis, Message Broker, & DB/RDS lengkap dengan NetworkPolicy, RBAC, & simulasi serangan. |

### 3. Git, GitOps & Software Deployments (`docs/devops-gitops/`)

| Dokumen | Ringkasan |
| :--- | :--- |
| [Panduan & Cheatsheet Git CLI](docs/devops-gitops/git-cheatsheet-guide.md) | Operasi harian Git, branching, stashing, undo/recovery (`reset`, `revert`, `reflog`), strategi branching tim, & resep kasus nyata. |
| [Panduan Lengkap GitOps](docs/devops-gitops/gitops-guide.md) | Konsep & arsitektur GitOps, Argo CD & Flux, Secret Management, cheatsheet CLI, use case, & troubleshooting. |
| [Panduan Lengkap Software Deployments](docs/devops-gitops/software-deployments-guide.md) | Strategi rilis (Rolling, Blue-Green, Canary, Feature Flags), Zero-Downtime, Expand & Contract DB, Rollback vs Roll Forward, & metrik DORA. |
| [Software Deployment di Tahun 2026 (ID)](docs/devops-gitops/octopus-software-deployment-2026-id.md) | Strategi, 5 tahapan deployment modern, dan checklist lengkap mengacu pada referensi Octopus Deploy. |

### 4. Cloud Architecture, Multi-Cloud & Security (`docs/cloud-architecture/`)

| Dokumen | Ringkasan |
| :--- | :--- |
| [Layanan Multi-Cloud (AWS, GCP, Azure & OCI)](docs/cloud-architecture/cloud-services-aws-gcp-azure-oci.md) | Pemetaan layanan lintas 4 cloud provider, fungsi tiap kategori, konfigurasi wajib produksi, & blueprint arsitektur. |
| [Panduan Lengkap Cloud Landing Zone](docs/cloud-architecture/cloud-landing-zone-guide.md) | Multi-account/multi-environment Landing Zone (AWS Control Tower, GCP, Azure, OCI, Tencent Cloud), guardrail, & compliance (OJK/ISO 27001/UU PDP). |
| [Panduan Lengkap DevSecOps & SecOps Multi-Cloud](docs/cloud-architecture/devsecops-secops-cloud-guide.md) | Gabungan Shift-Left DevSecOps dan Cloud SOC / SecOps (Runtime Detection, SIEM/SOAR, Automated Incident Response) di AWS, GCP, Azure, & OCI. |
| [Matriks Skill & Panduan Kompetensi DevSecOps](docs/cloud-architecture/devsecops-skills-matrix-guide.md) | Peta level kompetensi wajib & panduan teknis: Java/Spring Security (code review), Jenkins hardening & DevSecOps pipeline, Golang review, serta Cloud Security (Alibaba Cloud & AWS: IAM, Network, Secrets). |
| [Bedah JD & Use Case: Lead Cloud Solution Architect](docs/cloud-architecture/lead-cloud-solution-architect-jd-usecases.md) | Bedah tanggung jawab, kualifikasi, dan use case arsitektur nyata Lead Cloud Solution Architect di sektor Asuransi / FSI. |
| [Panduan Lengkap Teleport (Server, Agent, CLI & Troubleshooting)](docs/cloud-architecture/teleport-guide.md) | Instalasi `curl` Server (semua Linux) & Agent (semua OS), konfigurasi Linux/Windows (AD, Non-AD RDP, OpenSSH)/macOS/K8s/DB/App/Machine ID, cheatsheet `tsh`/`tctl`/`teleport`/`tbot`, & troubleshooting playbook. |

#### Matriks Skill DevSecOps (Ringkasan Cepat)

Ringkasan level kompetensi dari [Matriks Skill & Panduan Kompetensi DevSecOps](docs/cloud-architecture/devsecops-skills-matrix-guide.md) — klik setiap skill untuk langsung membaca panduan detailnya:

| Skill | Level yang Dibutuhkan | Panduan Detail |
| :--- | :--- | :--- |
| **Java / Spring** | Bisa *code review* dan paham **Spring Security**, **wajib** | [Baca bagian Java/Spring](docs/cloud-architecture/devsecops-skills-matrix-guide.md#2-java--spring--secure-code-review--spring-security-wajib) |
| **Jenkins / CI-CD** | Bisa *hardening* dan membuat **DevSecOps pipeline**, **wajib** | [Baca bagian Jenkins/CI-CD](docs/cloud-architecture/devsecops-skills-matrix-guide.md#3-jenkins--ci-cd--hardening--devsecops-pipeline-wajib) |
| **Golang** | Bisa baca dan *review*, **nice-to-have sampai wajib** | [Baca bagian Golang](docs/cloud-architecture/devsecops-skills-matrix-guide.md#4-golang--membaca-kode--secure-code-review-nice-to-have-sampai-wajib) |
| **Cloud (Alibaba / AWS)** | **IAM, Network, Secrets**, **wajib** | [Baca bagian Cloud Alibaba/AWS](docs/cloud-architecture/devsecops-skills-matrix-guide.md#5-cloud-alibaba-cloud--aws--iam-network--secrets-wajib) |

---

## Sample Templates (`samples/`)

Lihat dokumentasi lengkap penggunaan di [samples/README.md](samples/README.md).

- **Terraform AWS** — [samples/aws/](samples/aws/) (VPC, Subnets, Security Group, EC2, IAM Role/Policy, OIDC)
- **Terraform GCP** — [samples/gcp/](samples/gcp/) (VPC, Cloud NAT, Private VM, Service Account, Custom Role, GitHub WIF)
- **Terraform Azure** — [samples/azure/](samples/azure/) (Resource Group, VNet, NSG, VM, Managed Identity, Custom RBAC)
- **AWS CloudFormation** — [samples/aws-cloudformation/](samples/aws-cloudformation/) ([README](samples/aws-cloudformation/README.md), Nested Stacks untuk Network, IAM, & Compute + parameter `dev`/`prod`)
- **Ansible** — [samples/ansible/](samples/ansible/) ([README](samples/ansible/README.md), Modular Configuration Management: `ansible.cfg`, Inventory `dev`/`prod` + AWS EC2 Dynamic Inventory, Roles `os_hardening` & `nginx_app`, Playbooks `site.yml` / `hardening.yml` / `patching.yml`, serta contoh Ansible Vault)

> **Catatan Peran Template**: **Terraform** & **AWS CloudFormation** digunakan untuk **Day-0/1 Infrastructure Provisioning** (membangun VPC/VNet, Subnet, Firewall/SG/NSG, VM/EC2, dan IAM/RBAC secara *stateful*), sedangkan **Ansible** digunakan sebagai pasangan **Day-1/2 Configuration Management** (melakukan OS hardening, konfigurasi firewall UFW/Fail2ban, setup Nginx reverse proxy, dan OS patching secara *agentless* & *idempotent* di dalam VM yang sudah dibuat).

---

## Catatan Penggunaan

- Pastikan selalu menyalin file `terraform.tfvars.example` menjadi `terraform.tfvars` sebelum menjalankan Terraform/OpenTofu. File `.tfvars`, `.tfstate`, dan kredensial sudah otomatis diabaikan oleh [`.gitignore`](.gitignore).
- Untuk sample **Ansible**, install terlebih dahulu koleksi Galaxy (`ansible-galaxy collection install -r collections/requirements.yml`), lalu salin `vault.yml.example` menjadi `vault.yml` dan enkripsi dengan `ansible-vault encrypt`. File password vault (`.vault_pass`, `vault_pass.txt`) serta `*.retry` sudah otomatis diabaikan oleh [`.gitignore`](.gitignore).
