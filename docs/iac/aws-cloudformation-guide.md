# Panduan Lengkap AWS CloudFormation: Konsep, Template YAML, CLI Cheatsheet, CI/CD, Security VA, Perbandingan & Troubleshooting

Panduan komprehensif penggunaan **AWS CloudFormation** (native Infrastructure as Code milik AWS), mencakup arsitektur & manajemen state otomatis oleh AWS, anatomi template YAML, *Intrinsic Functions*, **Change Sets**, **Nested Stacks**, **StackSets** (multi-account/multi-region), **Drift Detection**, contoh lengkap **Infra + IAM**, **Cheatsheet AWS CLI**, **CI/CD & Security Tools (`cfn-lint`, `cfn-guard`, Checkov, Trivy)**, perbandingan **CloudFormation vs Terraform vs OpenTofu**, dan **Troubleshooting**.

---

## Daftar Isi

1. [Pengenalan & Cara Kerja AWS CloudFormation](#1-pengenalan--cara-kerja-aws-cloudformation)
2. [Anatomi Template CloudFormation & Intrinsic Functions](#2-anatomi-template-cloudformation--intrinsic-functions)
3. [Konsep Penting: Change Sets, Rollback, Nested Stacks, StackSets & Drift](#3-konsep-penting-change-sets-rollback-nested-stacks-stacksets--drift)
4. [Contoh Lengkap Template YAML: Infra (VPC + EC2) & Least-Privilege IAM](#4-contoh-lengkap-template-yaml-infra-vpc--ec2--least-privilege-iam)
5. [Detail Command Line & Cheatsheet AWS CLI (`aws cloudformation`)](#5-detail-command-line--cheatsheet-aws-cli-aws-cloudformation)
6. [Use Case CI/CD & Security / VA Check (`cfn-lint`, `cfn-guard`, Trivy, Checkov)](#6-use-case-cicd--security--va-check-cfn-lint-cfn-guard-trivy-checkov)
7. [Perbandingan AWS CloudFormation vs Terraform vs OpenTofu](#7-perbandingan-aws-cloudformation-vs-terraform-vs-opentofu)
8. [Troubleshooting Masalah Umum CloudFormation](#8-troubleshooting-masalah-umum-cloudformation)

---

## 1. Pengenalan & Cara Kerja AWS CloudFormation

**AWS CloudFormation** adalah layanan **Infrastructure as Code (IaC) native** dari AWS yang memungkinkan kita mendefinisikan dan mengelola seluruh resource AWS secara deklaratif menggunakan file template **YAML** (direkomendasikan karena ringkas & mendukung komentar) atau **JSON**.

### Perbedaan Fundamental Cara Kerja State (CloudFormation vs Terraform)

```text
+-----------------------+       +-------------------------------+       +---------------------+
| Template YAML / JSON  | ----> |  AWS CloudFormation Service   | ----> |  AWS Resources      |
| (Git Repo / S3)       |       |  - Managed State (otomatis!)  |       |  (VPC, EC2, IAM...) |
+-----------------------+       |  - Locking Otomatis per Stack |       +---------------------+
                                |  - Automatic Rollback saat    |
                                |    terjadi error!             |
                                +-------------------------------+
```

- **State Dikelola Penuh oleh AWS (Managed State)**: Anda **TIDAK perlu** membuat bucket S3 khusus state atau mengatur state locking manual! Setiap deployment menjadi sebuah **Stack** di AWS, dan AWS sendiri yang menyimpan state serta mencegah dua update berjalan bersamaan pada stack yang sama.
- **Automatic Rollback**: Jika pembuatan resource ke-8 gagal dari 10 resource, CloudFormation secara otomatis melakukan **rollback** (menghapus 7 resource yang sempat terbuat atau mengembalikan ke konfigurasi sebelum update) sehingga infrastruktur tidak menggantung setengah jadi.
- **Gratis**: Tidak ada biaya tambahan untuk layanan CloudFormation itu sendiri; Anda hanya membayar resource AWS yang dibuat.
- **Ekosistem Turunan**:
  - **AWS SAM** (*Serverless Application Model*): *Transform* di atas CloudFormation khusus serverless (Lambda, API Gateway, DynamoDB).
  - **AWS CDK** (*Cloud Development Kit*): Menulis infrastruktur dengan TypeScript/Python/Go/Java yang pada akhirnya di-compile (`cdk synth`) menjadi template CloudFormation!

---

## 2. Anatomi Template CloudFormation & Intrinsic Functions

### 2.1. Struktur Blok Template YAML

```yaml
AWSTemplateFormatVersion: "2010-09-09"   # Versi format resmi CloudFormation (tetap selalu tanggal ini)
Description: Deskripsi singkat stack     # Opsional tapi sangat dianjurkan

Metadata:                                # Metadata UI Console (AWS::CloudFormation::Interface)
  ...

Parameters:                              # Input dinamis (setara `variables.tf` di Terraform)
  Environment:
    Type: String
    Default: dev
    AllowedValues: [dev, staging, prod]

Mappings:                                # Tabel lookup statis key-value (misal AMI per region)
  RegionMap:
    ap-southeast-1:
      InstanceType: t3.micro

Conditions:                              # Logika boolean (setara ternary / count condition)
  IsProd: !Equals [!Ref Environment, prod]

Transform:                               # Macro / ekstensi (misal AWS::Serverless-2016-10-31 atau AWS::LanguageExtensions)
  - AWS::LanguageExtensions

Resources:                               # WAJIB — daftar resource AWS yang dibuat
  MyBucket:
    Type: AWS::S3::Bucket
    DeletionPolicy: Retain               # Jangan hapus bucket fisik saat stack di-delete!
    UpdateReplacePolicy: Retain
    Properties:
      BucketName: !Sub "mycompany-${Environment}-${AWS::AccountId}"

Outputs:                                 # Nilai keluaran & cross-stack Export (setara `outputs.tf`)
  BucketName:
    Description: Nama S3 bucket
    Value: !Ref MyBucket
    Export:
      Name: !Sub "${AWS::StackName}-BucketName"
```

### 2.2. Intrinsic Functions & Pseudo Parameters yang Wajib Dikuasai

| Fungsi / Pseudo Parameter | Fungsi & Contoh YAML |
| :--- | :--- |
| `!Ref <LogicalID>` | Mengambil nilai `Parameter` atau ID utama dari sebuah `Resource` (`!Ref MyVPC` → `vpc-012345`). |
| `!GetAtt Resource.Attr` | Mengambil atribut spesifik dari resource (`!GetAtt AppRole.Arn`, `!GetAtt WebEC2.PrivateIp`). |
| `!Sub "text-${Var}"` | Interpolasi string (paling sering dipakai!): `!Sub "arn:aws:s3:::${BucketName}/*"`. |
| `!Join [",", [a, b]]` | Menggabungkan list string dengan delimiter tertentu. |
| `!FindInMap [Map, Key1, Key2]` | Membaca nilai dari blok `Mappings`. |
| `!If [Cond, ValTrue, ValFalse]` | Percabangan kondisional berdasarkan blok `Conditions`. |
| `!Select [0, !GetAZs ""]` | Memilih elemen ke-N dari daftar Availability Zones di region aktif. |
| `!Cidr [ipBlock, count, cidrBits]` | Menghitung subnet CIDR secara dinamis. |
| `!ImportValue ExportName` | Membaca nilai `Export` dari stack CloudFormation lain di region & akun yang sama. |
| `Fn::ForEach` | Looping pembuatan resource/property (membutuhkan `Transform: AWS::LanguageExtensions`). |
| `AWS::Region` / `AWS::AccountId` / `AWS::StackName` | **Pseudo Parameters** bawaan AWS yang otomatis terisi saat runtime (seperti `data "aws_caller_identity"` di Terraform). |
| `AWS::NoValue` | Menghapus properti secara kondisional di dalam `!If`. |

---

## 3. Konsep Penting: Change Sets, Rollback, Nested Stacks, StackSets & Drift

1. **Change Sets (Setara `terraform plan`)**:
   - Sebelum meng-update stack produksi, **selalu buat Change Set** (`create-change-set`) terlebih dahulu. Change Set menampilkan preview perubahan (`Add`, `Modify`, `Remove`, dan kolom **`Replacement: True/False`** — sangat penting agar database/VM tidak mendadak di-replace!). Setelah di-review, baru dieksekusi dengan `execute-change-set`.
2. **`DeletionPolicy` & `UpdateReplacePolicy`**:
   - **`Retain`**: Saat stack dihapus atau resource di-replace, resource nyata (misal RDS/S3) **tetap dipertahankan di AWS** (tidak ikut terhapus).
   - **`Snapshot`**: Otomatis mengambil snapshot (RDS, EBS, ElastiCache) sebelum dihapus.
   - **`Delete`** *(default)*: Resource ikut dihapus.
   - **Termination Protection**: Fitur pengaman di level Stack (`--enable-termination-protection`) agar stack produksi tidak bisa terhapus tidak sengaja.
3. **Nested Stacks (Setara Terraform Modules)**:
   - Satu *Root Stack* dapat memanggil template lain melalui resource `AWS::CloudFormation::Stack` dengan `TemplateURL` di S3. Cocok untuk memecah template besar dan menggunakan ulang komponen jaringan/IAM.
4. **Cross-Stack References (`Export` & `!ImportValue`)**:
   - Stack Network mengekspor `VpcId` via `Outputs.Export`, lalu Stack Aplikasi mengimpornya via `!ImportValue`.
   - *Peringatan*: Anda **tidak bisa menghapus atau mengubah nilai `Export`** selama masih ada stack lain yang mengimpornya (strict dependency lock!). Alternatif lebih *loosely coupled*: simpan nilai di **AWS SSM Parameter Store**.
5. **CloudFormation StackSets (Multi-Account & Multi-Region)**:
   - Fitur native unggulan CloudFormation untuk men-deploy template yang sama (misal IAM Guardrails, Config Rules, Security Baseline) secara otomatis ke **puluhan/ratusan AWS Accounts & Regions** dalam AWS Organizations sekaligus!
6. **Drift Detection**:
   - Mengecek apakah seseorang mengubah resource secara manual di AWS Console (`detect-stack-drift`). Berbeda dengan Terraform yang langsung menyinkronkan drift saat `apply`, CloudFormation melaporkan status `IN_SYNC` / `DRIFTED` dan detail perbedaan properti agar Anda bisa melakukan remediasi.
7. **Resource Import**:
   - CloudFormation mendukung mengimpor resource AWS yang sudah dibuat manual ke dalam stack yang ada (syarat: resource di template wajib memiliki `DeletionPolicy: Retain`).

---

## 4. Contoh Lengkap Template YAML: Infra (VPC + EC2) & Least-Privilege IAM

Simpan sebagai `infra-iam-stack.yaml` — mencakup **VPC + Private Subnet + Security Group + Least-Privilege IAM Role & Instance Profile (SSM tanpa SSH port 22) + Private EC2 (IMDSv2 + Encrypted EBS)**:

```yaml
AWSTemplateFormatVersion: "2010-09-09"
Description: Sample AWS CloudFormation — Private Network, Least-Privilege IAM Role, & Hardened EC2

Parameters:
  ProjectName:
    Type: String
    Default: demo-app
  Environment:
    Type: String
    Default: dev
    AllowedValues: [dev, staging, prod]
  VpcCidr:
    Type: String
    Default: 10.10.0.0/16
  PrivateSubnetCidr:
    Type: String
    Default: 10.10.11.0/24
  InstanceType:
    Type: String
    Default: t3.micro
  AppBucketArn:
    Type: String
    Default: arn:aws:s3:::demo-app-assets-dev
  # Mengambil AMI Ubuntu terbaru secara dinamis dari AWS SSM Public Parameter!
  LatestUbuntuAmiId:
    Type: AWS::SSM::Parameter::Value<AWS::EC2::Image::Id>
    Default: /aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id

Resources:
  # ============================================================================
  # 1. NETWORK LAYER (VPC, Private Subnet, Security Group)
  # ============================================================================
  AppVpc:
    Type: AWS::EC2::VPC
    Properties:
      CidrBlock: !Ref VpcCidr
      EnableDnsSupport: true
      EnableDnsHostnames: true
      Tags:
        - Key: Name
          Value: !Sub "${ProjectName}-${Environment}-vpc"
        - Key: ManagedBy
          Value: CloudFormation

  PrivateSubnet:
    Type: AWS::EC2::Subnet
    Properties:
      VpcId: !Ref AppVpc
      CidrBlock: !Ref PrivateSubnetCidr
      AvailabilityZone: !Select [0, !GetAZs ""]
      MapPublicIpOnLaunch: false
      Tags:
        - Key: Name
          Value: !Sub "${ProjectName}-${Environment}-private-1"

  AppSecurityGroup:
    Type: AWS::EC2::SecurityGroup
    Properties:
      GroupName: !Sub "${ProjectName}-${Environment}-app-sg"
      GroupDescription: Internal HTTP only + HTTPS egress
      VpcId: !Ref AppVpc
      SecurityGroupIngress:
        - IpProtocol: tcp
          FromPort: 8080
          ToPort: 8080
          CidrIp: !Ref VpcCidr
          Description: Allow internal VPC traffic on port 8080
      SecurityGroupEgress:
        - IpProtocol: tcp
          FromPort: 443
          ToPort: 443
          CidrIp: 0.0.0.0/0
          Description: Allow HTTPS outbound for AWS APIs & SSM

  # ============================================================================
  # 2. IAM LAYER (Least-Privilege Role + Instance Profile)
  # ============================================================================
  AppIamRole:
    Type: AWS::IAM::Role
    Properties:
      RoleName: !Sub "${ProjectName}-${Environment}-ec2-role"
      AssumeRolePolicyDocument:
        Version: "2012-10-17"
        Statement:
          - Effect: Allow
            Principal:
              Service: ec2.amazonaws.com
            Action: sts:AssumeRole
      ManagedPolicyArns:
        # Akses shell aman lewat SSM Session Manager tanpa membuka port 22 SSH!
        - arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore
      Policies:
        - PolicyName: AppLeastPrivilegeS3AndSSM
          PolicyDocument:
            Version: "2012-10-17"
            Statement:
              - Sid: AllowAppBucketAccess
                Effect: Allow
                Action:
                  - s3:GetObject
                  - s3:PutObject
                  - s3:ListBucket
                Resource:
                  - !Ref AppBucketArn
                  - !Sub "${AppBucketArn}/*"
              - Sid: AllowReadAppParameters
                Effect: Allow
                Action:
                  - ssm:GetParameter
                  - ssm:GetParametersByPath
                Resource: !Sub "arn:aws:ssm:${AWS::Region}:${AWS::AccountId}:parameter/${ProjectName}/${Environment}/*"

  AppInstanceProfile:
    Type: AWS::IAM::InstanceProfile
    Properties:
      InstanceProfileName: !Sub "${ProjectName}-${Environment}-ec2-profile"
      Roles:
        - !Ref AppIamRole

  # ============================================================================
  # 3. COMPUTE LAYER (Hardened Private EC2 dengan IMDSv2 & Encrypted gp3)
  # ============================================================================
  AppLaunchTemplate:
    Type: AWS::EC2::LaunchTemplate
    Properties:
      LaunchTemplateName: !Sub "${ProjectName}-${Environment}-lt"
      LaunchTemplateData:
        MetadataOptions:
          HttpEndpoint: enabled
          HttpTokens: required # Wajib IMDSv2

  AppInstance:
    Type: AWS::EC2::Instance
    Properties:
      ImageId: !Ref LatestUbuntuAmiId
      InstanceType: !Ref InstanceType
      SubnetId: !Ref PrivateSubnet
      SecurityGroupIds:
        - !Ref AppSecurityGroup
      IamInstanceProfile: !Ref AppInstanceProfile
      LaunchTemplate:
        LaunchTemplateId: !Ref AppLaunchTemplate
        Version: !GetAtt AppLaunchTemplate.LatestVersionNumber
      BlockDeviceMappings:
        - DeviceName: /dev/sda1
          Ebs:
            VolumeType: gp3
            VolumeSize: 20
            Encrypted: true
            DeleteOnTermination: true
      Tags:
        - Key: Name
          Value: !Sub "${ProjectName}-${Environment}-ec2"

Outputs:
  VpcId:
    Description: ID VPC
    Value: !Ref AppVpc
    Export:
      Name: !Sub "${AWS::StackName}-VpcId"
  AppRoleArn:
    Description: ARN IAM Role Aplikasi
    Value: !GetAtt AppIamRole.Arn
  InstancePrivateIp:
    Description: Private IP EC2
    Value: !GetAtt AppInstance.PrivateIp
```

---

## 5. Detail Command Line & Cheatsheet AWS CLI (`aws cloudformation`)

```bash
# --- 1. Validasi Template ---
aws cloudformation validate-template \
  --template-body file://infra-iam-stack.yaml

# --- 2. Deploy Cepat (Idempotent: otomatis Create atau Update + Change Set!) ---
# WAJIB sertakan --capabilities CAPABILITY_NAMED_IAM jika template membuat IAM Role bernama custom!
aws cloudformation deploy \
  --stack-name demo-app-dev \
  --template-file infra-iam-stack.yaml \
  --parameter-overrides Environment=dev InstanceType=t3.micro \
  --capabilities CAPABILITY_NAMED_IAM \
  --tags Project=demo-app Environment=dev

# Preview saja tanpa mengeksekusi (mirip `terraform plan`):
aws cloudformation deploy \
  --stack-name demo-app-dev \
  --template-file infra-iam-stack.yaml \
  --capabilities CAPABILITY_NAMED_IAM \
  --no-execute-changeset

# --- 3. Alur Change Set Eksplisit (Best Practice di Production CI/CD) ---
# Buat Change Set
aws cloudformation create-change-set \
  --stack-name demo-app-prod \
  --change-set-name cs-$(date +%Y%m%d-%H%M) \
  --change-set-type UPDATE \
  --template-body file://infra-iam-stack.yaml \
  --capabilities CAPABILITY_NAMED_IAM

# Lihat detail perubahan (periksa kolom Replacement!)
aws cloudformation describe-change-set \
  --stack-name demo-app-prod \
  --change-set-name cs-20261202-1430 \
  --query 'Changes[].ResourceChange.[Action,LogicalResourceId,ResourceType,Replacement]' \
  --output table

# Eksekusi Change Set setelah di-approve
aws cloudformation execute-change-set \
  --stack-name demo-app-prod \
  --change-set-name cs-20261202-1430

# Tunggu hingga selesai
aws cloudformation wait stack-update-complete --stack-name demo-app-prod

# --- 4. Inspeksi Stack, Event Error, Output, & Exports ---
aws cloudformation describe-stacks --stack-name demo-app-dev \
  --query 'Stacks[0].Outputs' --output table

# Cek log event (sangat berguna saat troubleshooting error / rollback!)
aws cloudformation describe-stack-events --stack-name demo-app-dev \
  --query 'StackEvents[?contains(ResourceStatus, `FAILED`)].[Timestamp,LogicalResourceId,ResourceStatusReason]' \
  --output table

aws cloudformation list-exports --output table

# --- 5. Drift Detection ---
DRIFT_ID=$(aws cloudformation detect-stack-drift --stack-name demo-app-dev --query 'StackDriftDetectionId' --output text)
aws cloudformation describe-stack-drift-detection-status --stack-drift-detection-id "$DRIFT_ID"
aws cloudformation describe-stack-resource-drifts --stack-name demo-app-dev \
  --stack-resource-drift-status-filters MODIFIED DELETED

# --- 6. Package Nested Stacks (upload otomatis ke S3) ---
aws cloudformation package \
  --template-file root.yaml \
  --s3-bucket mycompany-cfn-artifacts \
  --output-template-file packaged.yaml

# --- 7. Termination Protection & Delete Stack ---
aws cloudformation update-termination-protection \
  --stack-name demo-app-prod --enable-termination-protection

aws cloudformation delete-stack --stack-name demo-app-dev
aws cloudformation wait stack-delete-complete --stack-name demo-app-dev
```

---

## 6. Use Case CI/CD & Security / VA Check (`cfn-lint`, `cfn-guard`, Trivy, Checkov)

### 6.1. Tool Open-Source Security & Linting untuk CloudFormation

| Tool | Lisensi | Fungsi | Cara Menjalankan |
| :--- | :--- | :--- | :--- |
| **`cfn-lint`** *(AWS Official)* | Open-Source (MIT-0) | Linter resmi CloudFormation: validasi schema resource, properti valid per region, parameter, & best practices. | `cfn-lint infra-iam-stack.yaml` |
| **`cfn-guard`** *(AWS CloudFormation Guard)* | Open-Source (Apache 2.0) | Policy-as-Code resmi AWS (DSL khusus, mirip OPA) untuk compliance CIS/PCI/internal. | `cfn-guard validate -d infra-iam-stack.yaml -r rules/` |
| **Trivy** | Open-Source (Apache 2.0) | VA / Misconfiguration & Secret scanner untuk CloudFormation YAML/JSON. | `trivy config --severity HIGH,CRITICAL --exit-code 1 .` |
| **Checkov** | Open-Source (Apache 2.0) | 1.000+ security & compliance checks CloudFormation (CIS, SOC2, HIPAA). | `checkov -f infra-iam-stack.yaml --framework cloudformation` |
| **`cfn_nag`** *(Stelligent)* | Open-Source (MIT) | Scanner keamanan klasik khusus CloudFormation (cek IAM wildcard, SG `0.0.0.0/0`, unencrypted EBS/S3). | `cfn_nag_scan --input-path infra-iam-stack.yaml` |

### 6.2. Contoh Pipeline GitHub Actions untuk CloudFormation (OIDC + Security Gate + Change Set)

```yaml
name: AWS CloudFormation CI/CD

on:
  pull_request:
    branches: [main]
    paths: ["cfn/**"]
  push:
    branches: [main]
    paths: ["cfn/**"]

permissions:
  id-token: write
  contents: read

jobs:
  validate-and-scan:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Lint dengan cfn-lint
        run: |
          pip install cfn-lint
          cfn-lint cfn/**/*.yaml

      - name: Security VA Scan dengan Trivy
        uses: aquasecurity/trivy-action@0.28.0
        with:
          scan-type: config
          scan-ref: ./cfn
          severity: HIGH,CRITICAL
          exit-code: "1"

  deploy:
    needs: validate-and-scan
    runs-on: ubuntu-latest
    environment: production # Approval gate di GitHub Environments
    steps:
      - uses: actions/checkout@v4

      - name: Configure AWS Credentials (OIDC)
        uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: arn:aws:iam::123456789012:role/github-cfn-deployer
          aws-region: ap-southeast-1

      - name: Preview Change Set (di PR)
        if: github.event_name == 'pull_request'
        run: |
          aws cloudformation deploy \
            --stack-name demo-app-prod \
            --template-file cfn/infra-iam-stack.yaml \
            --capabilities CAPABILITY_NAMED_IAM \
            --no-execute-changeset

      - name: Deploy Stack (di push main)
        if: github.ref == 'refs/heads/main' && github.event_name == 'push'
        run: |
          aws cloudformation deploy \
            --stack-name demo-app-prod \
            --template-file cfn/infra-iam-stack.yaml \
            --capabilities CAPABILITY_NAMED_IAM
```

---

## 7. Perbandingan AWS CloudFormation vs Terraform vs OpenTofu

| Dimensi | AWS CloudFormation | Terraform | OpenTofu |
| :--- | :--- | :--- | :--- |
| **Cakupan Cloud** | **Khusus AWS** (plus pihak ketiga terbatas via Registry) | **Multi-Cloud & Hybrid** (AWS, GCP, Azure, OCI, Proxmox, K8s, Cloudflare, dll.) | **Multi-Cloud & Hybrid** (sama luasnya dengan Terraform) |
| **Manajemen State** | **100% Managed oleh AWS** (nol setup bucket/locking) | Harus kelola remote backend (S3/GCS/Azure/HCP) | Harus kelola remote backend + **native Client-Side Encryption** |
| **Automatic Rollback saat Error** | **Ya (otomatis & native!)** | Tidak (resource yang sudah dibuat tetap tertinggal di state; harus fix lalu re-apply) | Tidak (sama seperti Terraform) |
| **Bahasa Template** | YAML / JSON (cenderung verbose untuk logic kompleks) | HCL (ringkas, ekspresif, fungsi kaya, `for_each` kuat) | HCL + fitur tambahan (`enabled`, `provider for_each`, early eval) |
| **Multi-Account / Multi-Region** | **StackSets** bawaan AWS Organizations (sangat kuat!) | Membutuhkan multi-workspace / Terragrunt / HCP Stacks | Membutuhkan multi-workspace / Terragrunt / `provider for_each` |
| **Drift Remediation** | Deteksi drift native, tetapi remediasi manual/import ulang | Deteksi & remediasi otomatis langsung saat `plan`/`apply` | Deteksi & remediasi otomatis langsung saat `plan`/`apply` |
| **Lisensi & Biaya** | Layanan AWS gratis (bayar resource saja) | BSL 1.1 (CLI gratis; HCP/Enterprise berbayar) | **MPL 2.0** (100% Open-Source gratis) |
| **Kapan Sebaiknya Dipilih?** | Organisasi **100% AWS-only**, memakai **AWS CDK / SAM / AWS Control Tower / StackSets**, ingin nol beban kelola state & automatic rollback. | Organisasi **Multi-Cloud / Hybrid**, butuh bahasa ekspresif (HCL), ekosistem module luas, atau memakai HCP Terraform. | Sama seperti Terraform, tetapi membutuhkan **100% open-source (MPL 2.0)** dan **Client-Side State Encryption**. |

---

## 8. Troubleshooting Masalah Umum CloudFormation

### 8.1. `InsufficientCapabilitiesException` (`CAPABILITY_IAM` / `CAPABILITY_NAMED_IAM`)
- **Penyebab**: Template membuat IAM Role/User/Policy, dan AWS mewajibkan konfirmasi eksplisit agar tidak terjadi eskalasi hak akses diam-diam.
- **Solusi**: Tambahkan `--capabilities CAPABILITY_NAMED_IAM` (jika memberi nama custom seperti `RoleName: ...`) atau `--capabilities CAPABILITY_IAM` (jika nama auto-generated). Tambahkan `CAPABILITY_AUTO_EXPAND` jika memakai macro/nested transform seperti SAM.

### 8.2. Stack Berstatus `ROLLBACK_COMPLETE` (Gagal Saat Pembuatan Pertama)
- **Gejala**: Stack gagal dibuat dan langsung rollback, lalu saat Anda coba `update-stack` muncul error *"Stack is in ROLLBACK_COMPLETE state and can not be updated"*.
- **Solusi**: Stack yang gagal saat *create* pertama kali tidak bisa di-update — cek penyebab error di `describe-stack-events`, perbaiki template, **hapus stack tersebut** (`aws cloudformation delete-stack`), lalu buat ulang.

### 8.3. Stack Macet di `UPDATE_ROLLBACK_FAILED`
- **Penyebab**: Terjadi error saat update, lalu proses rollback-nya ikut gagal (biasanya karena resource sudah diubah manual di luar CloudFormation atau dependency baru).
- **Solusi**: Perbaiki kondisi manual di Console (jika ada), lalu lanjutkan rollback:
  ```bash
  aws cloudformation continue-update-rollback --stack-name <nama-stack>
  # Jika 1 resource spesifik benar-benar tidak bisa di-rollback, skip resource tersebut:
  aws cloudformation continue-update-rollback --stack-name <nama-stack> --resources-to-skip LogicalIdYangBermasalah
  ```

### 8.4. `DELETE_FAILED` (Contoh Klasik: S3 Bucket Tidak Kosong / Security Group Masih Dipakai)
- **Penyebab**: CloudFormation tidak bisa menghapus S3 bucket yang masih berisi objek/version, atau Subnet/SG yang masih dipakai ENI/LoadBalancer eksternal.
- **Solusi**:
  1. Kosongkan isi S3 bucket (termasuk semua object versions & delete markers) atau bersihkan ENI/resource eksternal yang menempel.
  2. Jalankan ulang `aws cloudformation delete-stack --stack-name <nama-stack>`.
  3. Jika ingin memaksa hapus stack sambil mempertahankan 1 resource yang macet:
     ```bash
     aws cloudformation delete-stack --stack-name <nama-stack> --retain-resources LogicalIdBucket
     ```

### 8.5. `Export cannot be deleted / updated as it is in use by stack ...`
- **Penyebab**: Stack A mengekspor nilai (`Export`) yang masih diimpor (`!ImportValue`) oleh Stack B.
- **Solusi**: Hapus/ubah referensi `!ImportValue` di Stack B terlebih dahulu (misal ganti ke nilai statis sementara atau migrasi ke SSM Parameter Store), update Stack B, baru ubah/hapus Export di Stack A.

### 8.6. `Circular dependency between resources`
- **Penyebab**: Resource A mereferensikan Resource B dan sebaliknya (misal dua Security Group saling mengizinkan ingress secara inline).
- **Solusi**: Pisahkan aturan menjadi resource terpisah (`AWS::EC2::SecurityGroupIngress` / `AWS::EC2::SecurityGroupEgress`).
