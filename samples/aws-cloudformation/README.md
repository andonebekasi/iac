# Sample AWS CloudFormation Modular (Nested Stacks): Infra + IAM + Compute

Direktori ini berisi **contoh proyek AWS CloudFormation modular** menggunakan arsitektur **Nested Stacks** (setara dengan pola *Root Module + Child Modules* di Terraform), lengkap dengan pemisahan parameter per environment (`dev` & `prod`).

---

## 1. Struktur Folder & Padanan Konsep dengan Terraform

```text
samples/aws-cloudformation/
├── README.md                       # Dokumentasi ini
├── root-stack.yaml                 # Root Orchestrator (setara `main.tf` + `variables.tf` + `outputs.tf` di Root Module)
├── parameters/
│   ├── dev.json                    # Nilai parameter dev (setara `dev.tfvars`)
│   └── prod.json                   # Nilai parameter prod (setara `prod.tfvars`)
└── nested-stacks/                  # Child Templates (setara folder `modules/` di Terraform)
    ├── 01-network.yaml             # Infra: VPC, 2 Public & 2 Private Subnets, IGW, RT, Security Group
    ├── 02-iam.yaml                 # IAM/RBAC: App Role + Instance Profile (SSM/S3), Auditor Group, GitHub OIDC
    └── 03-compute.yaml             # Compute: Launch Template (IMDSv2) + Private EC2 (Encrypted gp3)
```

| Komponen CloudFormation di Sample Ini | Padanan di Terraform (`samples/aws/`) |
| :--- | :--- |
| `root-stack.yaml` | Root Module (`main.tf`, `variables.tf`, `outputs.tf`) |
| `nested-stacks/01-network.yaml` | `modules/network/` |
| `nested-stacks/02-iam.yaml` | `modules/iam/` |
| `nested-stacks/03-compute.yaml` | Resource `aws_instance.app` di root `main.tf` |
| `parameters/dev.json` & `prod.json` | `dev.tfvars` & `prod.tfvars` |
| `!GetAtt NetworkStack.Outputs.PrivateSubnet1Id` | `module.network.private_subnet_ids[0]` |
| `aws cloudformation package` + `deploy --no-execute-changeset` | `terraform init` + `terraform plan` |
| `aws cloudformation deploy` / `execute-change-set` | `terraform apply` |
| Managed Stack State oleh AWS (otomatis!) | `backend "s3"` + `use_lockfile = true` |

---

## 2. Alur Kerja Antar-Template & Desain Keamanan

```text
parameters/dev.json (atau prod.json)
        │
        ▼
  [ root-stack.yaml ]
        ├──► NetworkStack (01-network.yaml) ──► Outputs: PrivateSubnet1Id, AppSecurityGroupId, VpcId
        │         (berjalan paralel)
        ├──► IamStack     (02-iam.yaml)     ──► Outputs: AppInstanceProfileName, AppRoleArn, GithubDeployerRoleArn
        │
        └──► ComputeStack (03-compute.yaml) ◄── Menunggu & menerima output dari NetworkStack + IamStack
```

### Detail Keamanan yang Diterapkan di Sample Ini

1. **Network (`01-network.yaml`)**:
   - Memisahkan Public & Private Subnets di 2 Availability Zones (`!Select [0/1, !GetAZs ""]`).
   - `AppSecurityGroup` **tidak membuka port 22 (SSH)** dan hanya mengizinkan port `8080` dari dalam `VpcCidr` serta egress `443` keluar.
2. **IAM / RBAC (`02-iam.yaml`)**:
   - **`AppIamRole` + `AppInstanceProfile`**: Prinsip *least privilege* (hanya akses bucket `AppBucketArn` dan SSM Parameter prefix proyek). Dilengkapi `AmazonSSMManagedInstanceCore` agar login ke server menggunakan **AWS SSM Session Manager** (tanpa SSH key & tanpa Public IP).
   - **`ReadOnlyDevelopersGroup`**: RBAC tim developer berbasis IAM Group (`ReadOnlyAccess`).
   - **`GithubOidcProvider` & `GithubDeployerRole`**: Dikontrol oleh `Condition: ShouldCreateGithubOidc`, membatasi akses CI/CD hanya untuk repo `GithubRepo` branch `main` tanpa static Access Key.
3. **Compute (`03-compute.yaml`)**:
   - Mengambil AMI Ubuntu 24.04 terbaru secara dinamis via `AWS::SSM::Parameter::Value<AWS::EC2::Image::Id>` (tidak hardcode `ami-xxxx` per region!).
   - Mewajibkan **IMDSv2** (`HttpTokens: required`) lewat `AppLaunchTemplate`.
   - Disk EBS **gp3 terenkripsi** (`Encrypted: true`), otomatis 50 GB + Detailed Monitoring saat `Environment == prod` (menggunakan `Condition: IsProd`).
   - Dilindungi **`DeletionPolicy: Retain`** & **`UpdateReplacePolicy: Retain`** agar VM tidak terhapus tidak sengaja saat stack update/delete.

---

## 3. Cara Menjalankan Sample CloudFormation

> **Prasyarat**: Anda membutuhkan **1 bucket S3 artifak** (misal `mycompany-cfn-templates-ap-southeast-1`) karena CloudFormation mewajibkan template *Nested Stacks* berada di S3. Perintah `aws cloudformation package` akan mengunggah file lokal `./nested-stacks/*.yaml` ke S3 secara otomatis!

### Langkah 1 — Validasi & Linting Lokal (Sebelum Deploy)

```bash
cd samples/aws-cloudformation

# Opsional: lint & security scan lokal
cfn-lint root-stack.yaml nested-stacks/*.yaml
trivy config --severity HIGH,CRITICAL .

# Validasi sintaks ke AWS API
aws cloudformation validate-template --template-body file://root-stack.yaml
```

### Langkah 2 — Package Nested Stacks ke S3

```bash
aws cloudformation package \
  --template-file root-stack.yaml \
  --s3-bucket CHANGE-ME-mycompany-cfn-templates \
  --s3-prefix demo-app \
  --output-template-file packaged-root.yaml
```
*(Perintah ini menghasilkan `packaged-root.yaml` di mana `TemplateURL: ./nested-stacks/...` sudah otomatis diganti menjadi URL S3 `https://s3...`)*

### Langkah 3 — Preview Perubahan (Change Set — Setara `terraform plan`)

```bash
aws cloudformation create-change-set \
  --stack-name demo-app-dev \
  --change-set-name preview-dev-01 \
  --change-set-type CREATE \
  --template-body file://packaged-root.yaml \
  --parameters file://parameters/dev.json \
  --capabilities CAPABILITY_NAMED_IAM CAPABILITY_AUTO_EXPAND

aws cloudformation describe-change-set \
  --stack-name demo-app-dev \
  --change-set-name preview-dev-01 \
  --query 'Changes[].ResourceChange.[Action,LogicalResourceId,ResourceType,Replacement]' \
  --output table
```

*(Untuk update stack yang sudah ada, ganti `--change-set-type UPDATE`)*

### Langkah 4 — Eksekusi Deploy

**Opsi A (Eksekusi Change Set yang baru di-review):**
```bash
aws cloudformation execute-change-set \
  --stack-name demo-app-dev \
  --change-set-name preview-dev-01

aws cloudformation wait stack-create-complete --stack-name demo-app-dev
```

**Opsi B (Satu perintah praktis `deploy` dengan file parameter JSON via `jq`):**
```bash
aws cloudformation deploy \
  --stack-name demo-app-dev \
  --template-file packaged-root.yaml \
  --parameter-overrides $(jq -r '.[] | "\(.ParameterKey)=\(.ParameterValue)"' parameters/dev.json) \
  --capabilities CAPABILITY_NAMED_IAM CAPABILITY_AUTO_EXPAND
```

### Langkah 5 — Lihat Outputs & Hapus Stack Setelah Latihan

```bash
# Lihat hasil output (VpcId, AppRoleArn, AppPrivateIp)
aws cloudformation describe-stacks \
  --stack-name demo-app-dev \
  --query 'Stacks[0].Outputs' \
  --output table

# Hapus stack saat selesai latihan
aws cloudformation delete-stack --stack-name demo-app-dev
aws cloudformation wait stack-delete-complete --stack-name demo-app-dev
```

> **Catatan**: Karena `AppInstance` di `03-compute.yaml` memakai `DeletionPolicy: Retain`, saat `delete-stack` dijalankan untuk latihan `dev`, EC2 fisiknya akan tetap dipertahankan di AWS (hapus manual di Console EC2 atau ubah `DeletionPolicy` menjadi `Delete` khusus untuk `dev`).
