# Panduan Lengkap Ansible & Perbandingannya dengan Terraform, OpenTofu, CloudFormation, & Azure Bicep

Panduan lengkap penggunaan **Ansible** (Configuration Management, Server Hardening, Application Deployment & Day-2 Automation), lengkap dengan penjelasan perbedaan mendasarnya dibanding **Terraform / OpenTofu / CloudFormation / Azure Bicep**, cara menggabungkan **Terraform + Ansible**, struktur proyek & Roles, contoh Playbook + Vault, Cheatsheet CLI, CI/CD, dan Troubleshooting.

---

## Daftar Isi

1. [Posisi Ansible di Dunia IaC: Provisioning vs Configuration Management](#1-posisi-ansible-di-dunia-iac-provisioning-vs-configuration-management)
2. [Cara Kerja & Arsitektur Ansible (Agentless & Idempotent)](#2-cara-kerja--arsitektur-ansible-agentless--idempotent)
3. [Struktur Proyek Standar Ansible & Konsep Inti](#3-struktur-proyek-standar-ansible--konsep-inti)
4. [Contoh Lengkap: Inventory, Playbook, Role Hardening + Nginx, & Ansible Vault](#4-contoh-lengkap-inventory-playbook-role-hardening--nginx--ansible-vault)
5. [Use Case Terbaik: Menggabungkan Terraform/OpenTofu + Ansible](#5-use-case-terbaik-menggabungkan-terraformopentofu--ansible)
6. [Cheatsheet Lengkap CLI Ansible](#6-cheatsheet-lengkap-cli-ansible)
7. [CI/CD, AWX/AAP, & Security Linting (`ansible-lint`, Molecule)](#7-cicd-awxaap--security-linting-ansible-lint-molecule)
8. [Matriks Perbandingan Lengkap Semua Tool IaC (Terraform vs OpenTofu vs CloudFormation vs Bicep vs Ansible)](#8-matriks-perbandingan-lengkap-semua-tool-iac)
9. [Troubleshooting Masalah Umum Ansible](#9-troubleshooting-masalah-umum-ansible)

---

## 1. Posisi Ansible di Dunia IaC: Provisioning vs Configuration Management

Banyak engineer sering bingung membandingkan **Ansible vs Terraform**. Keduanya berada di ekosistem **Infrastructure as Code / Automation**, tetapi memiliki **peran utama yang berbeda dan saling melengkapi**:

```text
+--------------------------------------------------+      +--------------------------------------------------+
| TAHAP 1: INFRASTRUCTURE PROVISIONING (Day 0/1)   |      | TAHAP 2: CONFIGURATION MANAGEMENT (Day 1/2)      |
| Tool: Terraform / OpenTofu / CloudFormation /    | ---> | Tool: Ansible                                    |
|       Azure Bicep                                |      |                                                  |
|                                                  |      | Fokus:                                           |
| Fokus:                                           |      | - Install paket OS (Nginx, Docker, Java, Agent)  |
| - Buat VPC, Subnet, Firewall, Load Balancer      |      | - OS Hardening (CIS Benchmark, SSH, UFW, sysctl) |
| - Buat VM/EC2, RDS, Kubernetes Cluster, IAM/RBAC |      | - Kelola file config (Jinja2 template) & service |
| - STATEFUL (melacak lifecycle create/update/del) |      | - OS Patching, Restart rolling, Deploy aplikasi  |
|                                                  |      | - STATELESS (eksekusi task idempotent via SSH)   |
+--------------------------------------------------+      +--------------------------------------------------+
```

**Apakah Ansible bisa membuat resource cloud (EC2/VPC)?**
*Secara teknis bisa* (lewat collection `amazon.aws`, `google.cloud`, `azure.azcollection`), **tetapi TIDAK disarankan untuk infrastruktur besar** karena Ansible **tidak memiliki State File** — jika Anda menghapus 1 baris VM dari playbook Ansible, Ansible **tidak tahu** harus menghapus VM lama di AWS! Sebaliknya, Terraform/OpenTofu **tidak cocok** untuk mengonfigurasi isi OS/patching/deploy aplikasi di dalam VM.

> **Kesimpulan Emas**: Gunakan **Terraform/OpenTofu/Bicep/CloudFormation** untuk **membangun rumah (infrastruktur cloud)**, dan gunakan **Ansible** untuk **mengisi perabotan, membersihkan, serta merawat isi rumah (OS, hardening, middleware, patching)**!

---

## 2. Cara Kerja & Arsitektur Ansible (Agentless & Idempotent)

```text
+---------------------------+
|      Control Node         |  (Laptop Admin / CI Runner / AWX)
|  - ansible-playbook       |
|  - inventory (hosts.yml)  |
|  - playbooks/ & roles/    |
+-------------+-------------+
              |  SSH (Linux/Network) atau WinRM (Windows)
              |  * AGENTLESS: tidak perlu install daemon/agent di target! *
      +-------+-------+---------------+
      v               v               v
+-----------+   +-----------+   +-----------+
| Web-01    |   | Web-02    |   | DB-01     |  (Managed Nodes: cukup ada Python3 & SSH)
+-----------+   +-----------+   +-----------+
```

- **Agentless**: Berbeda dengan Puppet/Chef/Salt, Anda tidak perlu menginstall dan merawat agent di ratusan server target — cukup akses **SSH** (+ Python 3) untuk Linux/macOS atau **WinRM/SSH** untuk Windows.
- **Idempotent (berbasis Module)**: Jika Anda menulis module `ansible.builtin.apt: name=nginx state=present`, dijalankan 1 kali atau 100 kali hasilnya sama (status `ok`, tidak menginstall ulang jika sudah ada). *(Pengecualian: module `shell` / `command` tidak otomatis idempotent kecuali diberi `creates:` / `changed_when:`)*.
- **Push-Based & Sequential**: Control node mendorong (*push*) task secara berurutan dari atas ke bawah ke server target secara paralel (`forks`).

---

## 3. Struktur Proyek Standar Ansible & Konsep Inti

```text
ansible-infra/
├── ansible.cfg                   # Konfigurasi default Ansible (inventory, ssh, forks, pipelining)
├── collections/
│   └── requirements.yml          # Daftar koleksi Galaxy eksternal (community.general, amazon.aws, dll.)
├── inventory/
│   ├── dev/
│   │   ├── hosts.yml             # Daftar server dev (atau dynamic inventory plugin)
│   │   └── group_vars/
│   │       └── all.yml           # Variabel bersama semua server dev
│   └── prod/
│       ├── hosts.yml             # Daftar server prod
│       └── group_vars/
│           ├── all.yml
│           ├── webservers.yml    # Variabel khusus grup webservers
│           └── vault.yml         # File terenkripsi Ansible Vault (password/token!)
├── playbooks/
│   ├── site.yml                  # Master playbook (memanggil playbook/role lain)
│   ├── hardening.yml             # Playbook khusus CIS OS hardening
│   └── patching.yml              # Playbook rutin OS security patching
└── roles/                        # Komponen reusable (setara `modules/` di Terraform!)
    └── web_hardening/
        ├── defaults/main.yml     # Variabel default (prioritas paling rendah)
        ├── vars/main.yml         # Variabel internal role
        ├── tasks/main.yml        # Daftar task yang dieksekusi
        ├── handlers/main.yml     # Aksi yang dipicu hanya jika ada perubahan (mis: reload nginx)
        ├── templates/            # File Jinja2 (.j2) dinamis (mis: nginx.conf.j2)
        └── files/                # File statis untuk disalin
```

---

## 4. Contoh Lengkap: Inventory, Playbook, Role Hardening + Nginx, & Ansible Vault

### 4.1. `ansible.cfg` (Optimasi Keamanan & Performa)
```ini
[defaults]
inventory          = inventory/prod/hosts.yml
roles_path         = ./roles
remote_user        = ubuntu
host_key_checking  = True
forks              = 20
stdout_callback    = yaml
retry_files_enabled = False

[privilege_escalation]
become             = True
become_method      = sudo

[ssh_connection]
pipelining         = True
ssh_args           = -o ControlMaster=auto -o ControlPersist=60s
```

### 4.2. Inventory Statis (`inventory/prod/hosts.yml`)
```yaml
all:
  children:
    webservers:
      hosts:
        web-prod-01:
          ansible_host: 10.10.11.21
        web-prod-02:
          ansible_host: 10.10.11.22
      vars:
        nginx_worker_connections: 1024
        app_port: 8080
```

### 4.3. Role Tasks (`roles/web_hardening/tasks/main.yml`)
```yaml
---
- name: Update cache & install paket dasar keamanan + Nginx
  ansible.builtin.apt:
    name:
      - nginx
      - ufw
      - fail2ban
      - unattended-upgrades
    state: present
    update_cache: true
    cache_valid_time: 3600

- name: Hardening SSH — matikan login root & password authentication
  ansible.builtin.lineinfile:
    path: /etc/ssh/sshd_config
    regexp: "{{ item.regexp }}"
    line: "{{ item.line }}"
    validate: "sshd -t -f %s" # Validasi sintaks SSH sebelum overwrite!
  loop:
    - { regexp: "^#?PermitRootLogin", line: "PermitRootLogin no" }
    - { regexp: "^#?PasswordAuthentication", line: "PasswordAuthentication no" }
  notify: Restart sshd

- name: Konfigurasi UFW Firewall (hanya izinkan SSH & HTTP/HTTPS)
  community.general.ufw:
    rule: allow
    port: "{{ item }}"
    proto: tcp
  loop: ["22", "80", "443"]

- name: Aktifkan UFW default deny incoming
  community.general.ufw:
    state: enabled
    direction: incoming
    policy: deny

- name: Deploy konfigurasi Nginx dari Jinja2 template
  ansible.builtin.template:
    src: nginx.conf.j2
    dest: /etc/nginx/sites-available/app.conf
    owner: root
    group: root
    mode: "0644"
  notify: Reload nginx

- name: Pastikan service Nginx aktif dan enabled saat boot
  ansible.builtin.service:
    name: nginx
    state: started
    enabled: true
```

### 4.4. Handlers (`roles/web_hardening/handlers/main.yml`)
```yaml
---
- name: Restart sshd
  ansible.builtin.service:
    name: ssh
    state: restarted

- name: Reload nginx
  ansible.builtin.service:
    name: nginx
    state: reloaded
```

### 4.5. Playbook Utama (`playbooks/site.yml`)
```yaml
---
- name: Hardening & Konfigurasi Web Servers Production
  hosts: webservers
  become: true
  serial: 1 # Rolling update: 1 server per giliran (minim downtime!)

  roles:
    - role: web_hardening
```

### 4.6. Mengamankan Rahasia dengan Ansible Vault
```bash
# Buat file secret terenkripsi (aman di-commit ke Git!)
ansible-vault create inventory/prod/group_vars/vault.yml

# Edit file terenkripsi
ansible-vault edit inventory/prod/group_vars/vault.yml

# Enkripsi 1 string saja untuk diselipkan di file YAML biasa
ansible-vault encrypt_string 'SuperSecretDBPass!' --name 'db_password'

# Jalankan playbook dengan vault password
ansible-playbook playbooks/site.yml --ask-vault-pass
# Atau di CI/CD via file password (jangan commit file password!):
ansible-playbook playbooks/site.yml --vault-password-file ~/.vault_pass
```

---

## 5. Use Case Terbaik: Menggabungkan Terraform/OpenTofu + Ansible

Pola industri yang paling bersih (**hindari `provisioner "remote-exec"` di Terraform** karena rapuh dan susah di-retry!). Gunakan salah satu dari 2 pola modern ini:

### Pola A — Dynamic Inventory Cloud (Paling Direkomendasikan!)
Terraform/OpenTofu membuat EC2 dengan tag `Role = "webserver"` dan `Environment = "prod"`. Lalu Ansible langsung membaca daftar IP server dari AWS API secara otomatis tanpa file `hosts.yml` manual!

```yaml
# inventory/prod/aws_ec2.yml (butuh collection: amazon.aws)
plugin: amazon.aws.aws_ec2
regions:
  - ap-southeast-1
filters:
  instance-state-name: running
  tag:Environment: prod
keyed_groups:
  - key: tags.Role
    prefix: role
compose:
  ansible_host: private_ip_address
```
Jalankan: `ansible-playbook -i inventory/prod/aws_ec2.yml playbooks/site.yml`

### Pola B — Generate Inventory dari Terraform Output (`local_file`)
```hcl
# Di Terraform: otomatis tulis file inventory untuk Ansible setelah `terraform apply`
resource "local_file" "ansible_inventory" {
  filename = "${path.module}/../ansible/inventory/generated_hosts.yml"
  content = templatefile("${path.module}/templates/hosts.tftpl", {
    web_ips = aws_instance.web[*].private_ip
  })
}
```
Lalu di pipeline CI/CD:
1. Stage 1: `terraform apply tfplan` → infrastruktur terbuat.
2. Stage 2: `ansible-playbook -i inventory/prod/aws_ec2.yml playbooks/site.yml` → OS di-hardening & aplikasi terpasang.

---

## 6. Cheatsheet Lengkap CLI Ansible

```bash
# --- Ad-Hoc Commands (Cek cepat ke banyak server sekaligus) ---
ansible all -m ping                                        # Uji konektivitas SSH & Python ke semua host
ansible webservers -m shell -a "uptime && df -h"           # Jalankan perintah cek disk/uptime paralel
ansible webservers -m setup -a "filter=ansible_memtotal*"  # Ambil facts OS/hardware server

# --- Menjalankan Playbook ---
ansible-playbook playbooks/site.yml                        # Eksekusi penuh
ansible-playbook playbooks/site.yml --check --diff         # DRY-RUN + tampilkan diff file (mirip `terraform plan`!)
ansible-playbook playbooks/site.yml --limit web-prod-01    # Jalankan hanya di 1 server spesifik
ansible-playbook playbooks/site.yml --tags "nginx,ufw"     # Jalankan task bertag tertentu saja
ansible-playbook playbooks/site.yml --skip-tags "reboot"   # Lewati task bertag tertentu
ansible-playbook playbooks/site.yml -e "app_port=9000"     # Override variabel via CLI
ansible-playbook playbooks/site.yml -vvv                   # Debug verbose (lihat perintah SSH & JSON response)
ansible-playbook playbooks/site.yml --syntax-check         # Cek sintaks YAML sebelum eksekusi

# --- Inventory, Galaxy & Vault ---
ansible-inventory --graph                                  # Visualisasi hierarki grup & host inventory
ansible-galaxy collection install -r collections/requirements.yml
ansible-galaxy role init roles/my_new_role                 # Generate kerangka folder role baru
ansible-vault encrypt secrets.yml                          # Enkripsi file existing
ansible-vault view secrets.yml                             # Baca isi file vault tanpa mengubahnya
```

---

## 7. CI/CD, AWX/AAP, & Security Linting (`ansible-lint`, Molecule)

- **`ansible-lint`** (Open-Source): Linter resmi Ansible untuk menangkap anti-pattern (misal pakai `shell` padahal ada module native, permission file terlalu longgar, deprecated syntax):
  ```bash
  ansible-lint playbooks/ roles/
  ```
- **Molecule** (Open-Source): Framework automated testing untuk Ansible Roles (menjalankan role di dalam container Docker/Podman lalu memverifikasi idempotency otomatis!).
- **AWX (Open-Source)** / **Red Hat Ansible Automation Platform (AAP — Enterprise)**: Web UI + RBAC + Scheduling + Credential Vault + Audit Log untuk menjalankan playbook Ansible di skala enterprise (setara peran HCP Terraform bagi Terraform).

---

## 8. Matriks Perbandingan Lengkap Semua Tool IaC

| Dimensi | Terraform | OpenTofu | AWS CloudFormation | Azure Bicep | Ansible |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Kategori Utama** | Provisioning IaC | Provisioning IaC | Provisioning IaC | Provisioning IaC | **Configuration Management & Automation** |
| **Fokus Tugas Terbaik** | Buat & kelola resource Multi-Cloud | Buat & kelola resource Multi-Cloud | Buat & kelola resource AWS | Buat & kelola resource Azure | **Isi OS, Hardening, Patching, Deploy App, Network Device** |
| **Cakupan Platform** | Multi-Cloud & On-Prem | Multi-Cloud & On-Prem | Khusus AWS | Khusus Azure | Linux, Windows, Network (Cisco/Mikrotik), Cloud |
| **Manajemen State** | Stateful (Remote State: S3/GCS/Blob/HCP) | Stateful (+ **Native Client-Side Encryption**) | **Managed State oleh AWS** (+ Auto Rollback) | **Managed oleh ARM** (+ Deployment Stacks) | **Stateless** (tidak menyimpan state file) |
| **Bahasa** | HCL | HCL | YAML / JSON | Bicep DSL | YAML (+ Jinja2) |
| **Dry-Run / Preview** | `terraform plan` (presisi tinggi) | `tofu plan` (presisi tinggi) | Change Sets | `what-if` | `--check --diff` (terbatas pada module yang mendukung) |
| **Lisensi** | BSL 1.1 (CLI gratis; HCP/Enterprise berbayar) | **MPL 2.0** (100% Open-Source) | Layanan AWS Gratis | **MIT** (100% Open-Source) | **GPLv3** (Community gratis; AAP berbayar) |
| **Kapan Dipakai?** | Multi-cloud / hybrid provisioning | Multi-cloud + wajib 100% open-source / state encryption | 100% AWS + StackSets / CDK / SAM | 100% Azure + Day-0 API + Deployment Stacks | Konfigurasi dalam VM/bare-metal, OS patching, Day-2 ops (**partner terbaik Terraform!**) |

---

## 9. Troubleshooting Masalah Umum Ansible

| Masalah | Penyebab | Solusi |
| :--- | :--- | :--- |
| **`UNREACHABLE! Failed to connect via ssh`** | Port 22 terblokir, salah `ansible_user`/private key, atau host key belum dikenal. | Uji manual dengan `ssh -i key.pem user@ip` atau jalankan `ansible all -m ping -vvv` untuk melihat detail kegagalan SSH. |
| **`Missing sudo password`** | `become: true` aktif tetapi user tidak punya `NOPASSWD` sudo di server target. | Jalankan dengan `--ask-become-pass` (`-K`) atau atur sudoers spesifik untuk user otomasi. |
| **`/usr/bin/python: not found`** | Server Ubuntu/RHEL minimal hanya punya `python3` di path berbeda. | Set `ansible_python_interpreter: /usr/bin/python3` di `group_vars/all.yml` atau install python3 lewat module `raw`. |
| **Playbook selalu melaporkan `changed` setiap kali dijalankan** | Memakai module `shell` / `command` tanpa kontrol idempotency. | Ganti ke module native (`apt`, `copy`, `template`, `lineinfile`). Jika terpaksa `command`, tambahkan `creates: /path/file` atau `changed_when: false`. |
| **Eksekusi sangat lambat pada ratusan server** | SSH connection dibuka ulang per task & `forks` default kecil (5). | Aktifkan `pipelining = True`, `ControlPersist=60s`, naikkan `forks = 20+` di `ansible.cfg`, dan gunakan `gather_facts: false` jika tidak butuh facts. |
| **Error `Decryption failed` pada Vault** | Password vault salah atau lupa menyertakan flag vault. | Pastikan `--ask-vault-pass` / `--vault-password-file` cocok dengan password saat enkripsi. |
