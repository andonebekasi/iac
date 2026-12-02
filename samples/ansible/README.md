# Sample Ansible Modular: OS Hardening, Nginx Reverse Proxy, Vault, & Day-2 Patching

Direktori ini berisi **contoh proyek Ansible modular** untuk **Configuration Management & Day-2 Operations** yang dirancang sebagai pasangan langsung dari template provisioning **Terraform** (`samples/aws/`, `samples/gcp/`, `samples/azure/`) dan **AWS CloudFormation** (`samples/aws-cloudformation/`).

> **Peran Utama**: Terraform / CloudFormation membangun infrastruktur cloud (*Day-0/1 Provisioning*: VPC, Subnet, VM, IAM), sedangkan **Ansible** mengonfigurasi isi OS di dalam VM (*Day-1/2 Configuration Management*: CIS/OS hardening, firewall, web server/reverse proxy, dan patching rutin). Untuk teori lengkap, baca [Panduan Lengkap Ansible](../../docs/iac/ansible-guide.md).

---

## 1. Struktur Direktori & Padanan Konsep dengan Terraform / CloudFormation

```text
samples/ansible/
├── README.md                                  # Dokumentasi ini
├── ansible.cfg                                # Konfigurasi default (inventory, roles_path, SSH pipelining, forks)
├── collections/
│   └── requirements.yml                       # Daftar Ansible Galaxy collections (community.general, ansible.posix, amazon.aws)
├── inventory/
│   ├── dev/
│   │   ├── hosts.yml                          # Daftar host statis environment dev
│   │   └── group_vars/
│   │       ├── all.yml                        # Variabel umum environment dev
│   │       └── vault.yml.example              # Contoh file secret dev (salin & enkripsi dengan ansible-vault)
│   └── prod/
│       ├── hosts.yml                          # Daftar host statis environment prod
│       ├── aws_ec2.yml                        # Dynamic Inventory AWS EC2 berbasis tag (Project=demo-app, Environment=prod)
│       └── group_vars/
│           ├── all.yml                        # Variabel umum environment prod (hardening lebih ketat)
│           ├── webservers.yml                 # Variabel khusus grup webservers di prod
│           └── vault.yml.example              # Contoh file secret prod (salin & enkripsi dengan ansible-vault)
├── playbooks/
│   ├── site.yml                               # Master playbook (mengorkestrasi hardening + nginx_app + healthcheck)
│   ├── hardening.yml                          # Playbook khusus OS baseline security hardening
│   └── patching.yml                           # Playbook rutin Day-2 OS security patching + safe rolling reboot
└── roles/                                     # Komponen reusable (setara `modules/` di Terraform)
    ├── os_hardening/                          # Role 1: Paket keamanan, SSH hardening, sysctl, UFW, Fail2ban, auto-updates
    │   ├── defaults/main.yml
    │   ├── tasks/main.yml
    │   ├── handlers/main.yml
    │   └── templates/jail.local.j2
    └── nginx_app/                             # Role 2: Nginx reverse proxy + security headers + rate limit + /healthz
        ├── defaults/main.yml
        ├── tasks/main.yml
        ├── handlers/main.yml
        └── templates/nginx_app.conf.j2
```

| Komponen Ansible di Sample Ini | Padanan Konsep di Terraform (`samples/aws/`) | Padanan di CloudFormation (`samples/aws-cloudformation/`) |
| :--- | :--- | :--- |
| `playbooks/site.yml` | Root Module `main.tf` | `root-stack.yaml` |
| `roles/os_hardening/` & `roles/nginx_app/` | `modules/network/` & `modules/iam/` | `nested-stacks/01-network.yaml`, dll. |
| `inventory/dev/` & `inventory/prod/` | `dev.tfvars` & `prod.tfvars` | `parameters/dev.json` & `prod.json` |
| `group_vars/all.yml` & `defaults/main.yml` | `variables.tf` + `locals.tf` | `Parameters:` & `Mappings:` |
| `ansible-playbook --check --diff` | `terraform plan` | `create-change-set` + `describe-change-set` |
| `ansible-playbook playbooks/site.yml` | `terraform apply` | `execute-change-set` / `deploy` |
| **Stateless** (idempotent via SSH) | **Stateful** (`backend.tf` Remote State) | **Managed Stack State** oleh AWS |

---

## 2. Alur Kerja End-to-End & Desain Keamanan

```text
[ Day-0/1: Terraform / CloudFormation ]
   Buat VPC, Private Subnet, SG, IAM/SSM, & EC2/VM (port app: 8080)
                     │
                     ▼  (Static hosts.yml ATAU Dynamic Inventory aws_ec2.yml)
[ Day-1/2: Ansible — playbooks/site.yml ]
   ├──► Tahap 1: hardening.yml ──► role: os_hardening (semua host, rolling 50%)
   │       • Install ufw, fail2ban, unattended-upgrades
   │       • Hardening SSH (PermitRootLogin no, PasswordAuthentication no, validasi `sshd -t -f %s`)
   │       • Kernel hardening via sysctl (/etc/sysctl.d/99-security-hardening.conf)
   │       • UFW firewall default deny incoming + allow port 22/80/443
   │       • Fail2ban SSH jail aktif (mode aggressive) + security auto-updates
   │
   └──► Tahap 2: webservers    ──► role: nginx_app (rolling update serial: 1)
           • Install Nginx + sembunyikan versi (`server_tokens off`)
           • Deploy Jinja2 reverse proxy ke backend `127.0.0.1:8080`
           • Security headers (`X-Frame-Options`, `X-Content-Type-Options`, `Referrer-Policy`) + rate limiting
           • Validasi sintaks (`nginx -t`) sebelum reload + verifikasi endpoint `/healthz`
```

### Desain Keamanan & Operasional di Sample Ini

1. **Zero Hardcoded Secret (Ansible Vault)**:
   - Contoh secret disediakan di `vault.yml.example` (aman di Git). Saat digunakan, salin ke `vault.yml` lalu enkripsi dengan `ansible-vault encrypt`. File password vault (`.vault_pass`, `vault_pass.txt`) sudah diabaikan otomatis oleh `.gitignore`.
2. **Validasi Sebelum Apply Config Kritis**:
   - Perubahan `/etc/ssh/sshd_config` selalu divalidasi dengan `validate: "sshd -t -f %s"` agar admin tidak terkunci (*locked out*) dari server.
   - Konfigurasi Nginx dicek lewat `nginx -t` sebelum reload.
3. **Rolling Update & Safe Patching (`serial: 1`)**:
   - Rollout Nginx di `site.yml` dan patching OS di `patching.yml` berjalan **1 server per giliran** untuk meminimalkan *downtime*.
   - Di `patching.yml`, reboot otomatis dinonaktifkan secara default (`patching_auto_reboot: false`) dan hanya dijalankan saat diminta eksplisit lewat `-e "patching_auto_reboot=true"`.
4. **FQCN & Idempotency**:
   - Seluruh task memakai *Fully Qualified Collection Names* (`ansible.builtin.*`, `ansible.posix.*`, `community.general.*`) sesuai standar Ansible modern dan `ansible-lint`.

---

## 3. Cara Menjalankan Sample Ansible

### Langkah 1 — Install Galaxy Collections

```bash
cd samples/ansible
ansible-galaxy collection install -r collections/requirements.yml
```

*(Opsional: jika memakai Dynamic Inventory AWS `inventory/prod/aws_ec2.yml`, pastikan Python environment memiliki `boto3` & `botocore` serta kredensial AWS aktif via `aws sso login` / IAM Role).*

### Langkah 2 — Siapkan Inventory & Enkripsi Secret dengan Ansible Vault

1. Sesuaikan IP target di `inventory/dev/hosts.yml` atau `inventory/prod/hosts.yml` (atau gunakan `inventory/prod/aws_ec2.yml` untuk auto-discovery EC2).
2. Salin & enkripsi file vault:
   ```bash
   cp inventory/dev/group_vars/vault.yml.example inventory/dev/group_vars/vault.yml
   # Edit nilai secret terlebih dahulu, lalu enkripsi:
   ansible-vault encrypt inventory/dev/group_vars/vault.yml
   ```

### Langkah 3 — Validasi Sintaks, Inventory & Konektivitas

```bash
# Cek struktur host & grup inventory
ansible-inventory -i inventory/dev/hosts.yml --graph

# Cek sintaks semua playbook
ansible-playbook playbooks/site.yml --syntax-check
ansible-playbook playbooks/hardening.yml --syntax-check
ansible-playbook playbooks/patching.yml --syntax-check

# (Opsional) Linting best-practice dengan ansible-lint
ansible-lint playbooks/ roles/

# Uji koneksi SSH & Python ke semua host dev
ansible -i inventory/dev/hosts.yml all -m ping
```

### Langkah 4 — Dry-Run (`--check --diff`, Setara `terraform plan`)

```bash
ansible-playbook -i inventory/dev/hosts.yml playbooks/site.yml --check --diff --ask-vault-pass
```

### Langkah 5 — Eksekusi Playbook

```bash
# 1. Jalankan full provisioning konfigurasi (Hardening + Nginx) di dev
ansible-playbook -i inventory/dev/hosts.yml playbooks/site.yml --ask-vault-pass

# 2. Jalankan khusus tag tertentu saja (misal hanya SSH & UFW)
ansible-playbook -i inventory/dev/hosts.yml playbooks/hardening.yml --tags "ssh,ufw"

# 3. Jalankan ke production menggunakan Dynamic Inventory AWS EC2
ansible-inventory -i inventory/prod/aws_ec2.yml --graph
ansible-playbook -i inventory/prod/aws_ec2.yml playbooks/site.yml --ask-vault-pass

# 4. Jalankan rutin Day-2 OS patching (tanpa reboot otomatis)
ansible-playbook -i inventory/prod/hosts.yml playbooks/patching.yml

# 5. Jalankan Day-2 OS patching dengan controlled rolling reboot
ansible-playbook -i inventory/prod/hosts.yml playbooks/patching.yml -e "patching_auto_reboot=true"
```

> **Catatan Akses Private VM**: Pada sample Terraform/CloudFormation di repo ini, VM berada di Private Subnet tanpa port 22 publik. Untuk menjalankan Ansible ke Private VM, jalankan Control Node dari Bastion/VPN internal, IAP tunnel (GCP), atau gunakan AWS SSM connection plugin (`community.aws.aws_ssm`) agar tetap *zero public SSH*.
