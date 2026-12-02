# Panduan Lengkap Azure Bicep: IaC Native Azure, Sintaks, Modules, Deployment Stacks, CLI Cheatsheet, CI/CD, Perbandingan & Troubleshooting

Panduan komprehensif mengenai **Azure Bicep** — bahasa **Infrastructure as Code (IaC)** deklaratif resmi dari Microsoft Azure yang dirancang sebagai penerus modern dari ARM JSON Template.

---

## Daftar Isi

1. [Apakah Azure Bicep Termasuk IaC? & Cara Kerjanya](#1-apakah-azure-bicep-termasuk-iac--cara-kerjanya)
2. [Sintaks & Konsep Inti Bicep](#2-sintaks--konsep-inti-bicep)
3. [Contoh Lengkap Modular Bicep: Network + RBAC + Private VM](#3-contoh-lengkap-modular-bicep-network--rbac--private-vm)
4. [Bicep Modules, `.bicepparam`, Private Registry, & Deployment Stacks](#4-bicep-modules-bicepparam-private-registry--deployment-stacks)
5. [Cheatsheet Lengkap CLI (`az bicep` & `az deployment` & `az stack`)](#5-cheatsheet-lengkap-cli-az-bicep--az-deployment--az-stack)
6. [Use Case CI/CD (GitHub Actions OIDC) & Security/Linting (PSRule, Trivy, Checkov)](#6-use-case-cicd-github-actions-oidc--securitylinting-psrule-trivy-checkov)
7. [Perbandingan Azure Bicep vs ARM JSON vs Terraform vs OpenTofu vs CloudFormation](#7-perbandingan-azure-bicep-vs-arm-json-vs-terraform-vs-opentofu-vs-cloudformation)
8. [Troubleshooting Masalah Umum Azure Bicep](#8-troubleshooting-masalah-umum-azure-bicep)

---

## 1. Apakah Azure Bicep Termasuk IaC? & Cara Kerjanya

**Ya — 100%!** **Azure Bicep** adalah tool **Infrastructure as Code (IaC) deklaratif native** milik Microsoft khusus untuk **Microsoft Azure** (setara dengan posisi **AWS CloudFormation** di AWS, tetapi dengan sintaks modern yang sangat mirip keringkasannya dengan HCL Terraform).

### Arsitektur & Keunggulan Utama Bicep

```text
+---------------------------+     Transpile      +-------------------------+     Azure API      +-------------------+
| main.bicep + modules/     | -----------------> | ARM Template JSON       | -----------------> | Azure Resource    |
| + dev.bicepparam          |   (otomatis oleh   | (intermediate artifact) |  What-If / Deploy  | Manager (ARM)     |
+---------------------------+    Azure CLI)      +-------------------------+                    | - Managed State!  |
                                                                                                | - Deployment Stack|
                                                                                                +-------------------+
```

1. **Zero State Management (Tanpa File `.tfstate`)**:
   - Sama seperti CloudFormation di AWS, Anda **tidak perlu** membuat Storage Account untuk menyimpan file state atau mengatur state locking manual. **Azure Resource Manager (ARM)** secara otomatis mengetahui kondisi resource nyata di Azure.
2. **Day-0 Support untuk Semua Layanan Azure**:
   - Begitu Microsoft merilis layanan atau versi API baru di Azure, Bicep langsung mendukungnya di hari pertama tanpa menunggu update provider pihak ketiga.
3. **Sintaks Jauh Lebih Bersih dari ARM JSON**:
   - File Bicep rata-rata 50–70% lebih pendek dari ARM JSON, mendukung komentar (`//`), interpolasi string (`'${prefix}-vnet'`), auto-dependency graph (tidak perlu menulis `dependsOn` manual jika sudah merujuk simbol resource), dan *IntelliSense* luar biasa di VS Code.
4. **Gratis & Open-Source (MIT License)**:
   - Bicep CLI & transpiler sepenuhnya gratis dan open-source dari Microsoft.
5. **What-If & Deployment Stacks**:
   - `az deployment ... what-if` berfungsi seperti `terraform plan` (preview `+ Create`, `~ Modify`, `- Delete`).
   - **Azure Deployment Stacks** memungkinkan pengelolaan lifecycle penuh satu grup resource (termasuk menghapus resource yang dihapus dari kode Bicep dan menerapkan **Deny Settings** agar tidak bisa diubah manual di portal!).

---

## 2. Sintaks & Konsep Inti Bicep

```bicep
// 1. Tentukan scope deployment (resourceGroup [default], subscription, managementGroup, tenant)
targetScope = 'resourceGroup'

// 2. Parameters + Decorators (validasi bawaan!)
@description('Nama environment target')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Lokasi region Azure')
param location string = resourceGroup().location

@secure() // Menyembunyikan nilai rahasia dari log deployment Azure
param sshPublicKey string

// 3. Variables (setara `locals` di Terraform)
var namePrefix = 'demo-${environment}'
var isProd = environment == 'prod'
var commonTags = {
  Environment: environment
  ManagedBy: 'Bicep'
}

// 4. Referensi resource yang SUDAH ada (setara `data` source di Terraform)
resource existingKeyVault 'Microsoft.KeyVault/vaults@2023-07-01' existing = {
  name: 'kv-shared-company'
}

// 5. Resource + Conditional (`if`) + Loops (`for`)
resource storageAccounts 'Microsoft.Storage/storageAccounts@2023-05-01' = [
  for suffix in ['logs', 'assets']: if (isProd) {
    name: replace('st${namePrefix}${suffix}', '-', '')
    location: location
    tags: commonTags
    sku: { name: 'Standard_LRS' }
    kind: 'StorageV2'
    properties: {
      minimumTlsVersion: 'TLS1_2'
      allowBlobPublicAccess: false
    }
  }
]

// 6. Outputs
output keyVaultUri string = existingKeyVault.properties.vaultUri
```

---

## 3. Contoh Lengkap Modular Bicep: Network + RBAC + Private VM

### Struktur Folder Proyek Bicep
```text
azure-bicep-sample/
├── main.bicep                  # Root template orchestrator
├── dev.bicepparam              # File parameter khusus dev (native Bicep!)
├── prod.bicepparam             # File parameter khusus prod
├── bicepconfig.json            # Konfigurasi linter & private registry alias
└── modules/
    ├── network.bicep           # VNet, App/DB Subnets, NSG (blokir internet inbound)
    └── rbac.bicep              # User-Assigned Managed Identity + Role Assignments
```

#### A. Child Module Network (`modules/network.bicep`)
```bicep
param namePrefix string
param location string
param vnetAddressPrefix string = '10.30.0.0/16'
param appSubnetPrefix string = '10.30.1.0/24'
param tags object = {}

resource nsg 'Microsoft.Network/networkSecurityGroups@2024-01-01' = {
  name: 'nsg-${namePrefix}-app'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'AllowInternalHTTP'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '8080'
          sourceAddressPrefix: 'VirtualNetwork'
          destinationAddressPrefix: '*'
        }
      }
      {
        name: 'DenyAllInternetInbound'
        properties: {
          priority: 4096
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
        }
      }
    ]
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2024-01-01' = {
  name: 'vnet-${namePrefix}'
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [vnetAddressPrefix]
    }
    subnets: [
      {
        name: 'snet-${namePrefix}-app'
        properties: {
          addressPrefix: appSubnetPrefix
          networkSecurityGroup: {
            id: nsg.id
          }
        }
      }
    ]
  }
}

output vnetId string = vnet.id
output appSubnetId string = vnet.properties.subnets[0].id
```

#### B. Child Module RBAC (`modules/rbac.bicep`)
```bicep
param namePrefix string
param location string
param developerGroupObjectId string = ''
param tags object = {}

// Built-in Role Definition IDs resmi Microsoft Azure
var keyVaultSecretsUserRoleId = subscriptionResourceId(
  'Microsoft.Authorization/roleDefinitions',
  '4633458b-17de-408a-b874-0445c86b69e6'
)
var readerRoleId = subscriptionResourceId(
  'Microsoft.Authorization/roleDefinitions',
  'acdd72a7-3385-48ef-bd42-f606fba81ae7'
)

// 1. User-Assigned Managed Identity (Keyless Auth untuk VM)
resource appIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-${namePrefix}-app'
  location: location
  tags: tags
}

// 2. Role Assignment: Managed Identity boleh membaca secrets di Key Vault dalam RG ini
resource kvSecretsAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, appIdentity.id, keyVaultSecretsUserRoleId)
  properties: {
    roleDefinitionId: keyVaultSecretsUserRoleId
    principalId: appIdentity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

// 3. RBAC Tim Developer: Assign Reader ke Entra ID Group (jika diisi)
resource devReaderAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (!empty(developerGroupObjectId)) {
  name: guid(resourceGroup().id, developerGroupObjectId, readerRoleId)
  properties: {
    roleDefinitionId: readerRoleId
    principalId: developerGroupObjectId
    principalType: 'Group'
  }
}

output managedIdentityId string = appIdentity.id
output managedIdentityPrincipalId string = appIdentity.properties.principalId
```

#### C. Root Template (`main.bicep`)
```bicep
param projectName string = 'demo-app'
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'
param location string = resourceGroup().location
param vmSize string = 'Standard_B1s'
param developerGroupObjectId string = ''
@secure()
param sshPublicKey string

var namePrefix = '${projectName}-${environment}'
var commonTags = {
  Project: projectName
  Environment: environment
  ManagedBy: 'Bicep'
}

// 1. Panggil Module Network
module network 'modules/network.bicep' = {
  name: 'deploy-network-${namePrefix}'
  params: {
    namePrefix: namePrefix
    location: location
    tags: commonTags
  }
}

// 2. Panggil Module RBAC
module rbac 'modules/rbac.bicep' = {
  name: 'deploy-rbac-${namePrefix}'
  params: {
    namePrefix: namePrefix
    location: location
    developerGroupObjectId: developerGroupObjectId
    tags: commonTags
  }
}

// 3. Compute: Private Linux VM menempel ke Subnet + User-Assigned Managed Identity
resource nic 'Microsoft.Network/networkInterfaces@2024-01-01' = {
  name: 'nic-${namePrefix}-app'
  location: location
  tags: commonTags
  properties: {
    ipConfigurations: [
      {
        name: 'internal'
        properties: {
          subnet: { id: network.outputs.appSubnetId }
          privateIPAllocationMethod: 'Dynamic'
        }
      }
    ]
  }
}

resource vm 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: 'vm-${namePrefix}-app'
  location: location
  tags: commonTags
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${rbac.outputs.managedIdentityId}': {}
    }
  }
  properties: {
    hardwareProfile: { vmSize: vmSize }
    osProfile: {
      computerName: 'vm-${namePrefix}'
      adminUsername: 'azureuser'
      linuxConfiguration: {
        disablePasswordAuthentication: true
        ssh: {
          publicKeys: [
            {
              path: '/home/azureuser/.ssh/authorized_keys'
              keyData: sshPublicKey
            }
          ]
        }
      }
    }
    storageProfile: {
      imageReference: {
        publisher: 'Canonical'
        offer: 'ubuntu-24_04-lts'
        sku: 'server'
        version: 'latest'
      }
      osDisk: {
        createOption: 'FromImage'
        managedDisk: { storageAccountType: 'Standard_LRS' }
      }
    }
    networkProfile: {
      networkInterfaces: [{ id: nic.id }]
    }
  }
}

output vnetId string = network.outputs.vnetId
output managedIdentityId string = rbac.outputs.managedIdentityId
output vmPrivateIp string = nic.properties.ipConfigurations[0].properties.privateIPAddress
```

#### D. File Parameter Native (`dev.bicepparam`)
```bicep
using './main.bicep'

param projectName = 'demo-app'
param environment = 'dev'
param vmSize = 'Standard_B1s'
param developerGroupObjectId = '11111111-2222-3333-4444-555555555555'
param sshPublicKey = readEnvironmentVariable('TF_SSH_PUBLIC_KEY') // Ambil dari env tanpa hardcode!
```

---

## 4. Bicep Modules, `.bicepparam`, Private Registry, & Deployment Stacks

1. **Private Module Registry (via Azure Container Registry / ACR)**:
   Tim Platform dapat mem-publish *Golden Module* Bicep ke ACR (`az bicep publish --file network.bicep --target br:myacr.azurecr.io/bicep/modules/network:v1.0.0`) lalu tim aplikasi cukup memanggil:
   ```bicep
   module net 'br:myacr.azurecr.io/bicep/modules/network:v1.0.0' = { ... }
   ```
   Tersedia juga **Azure Verified Modules (AVM)** — katalog module resmi terstandarisasi dari Microsoft (`br/public:avm/...`).
2. **Azure Deployment Stacks (Pengelolaan Lifecycle Penuh — Mengatasi Kelemahan ARM Klasik!)**:
   - Pada `az deployment group create` biasa (mode *Incremental*), jika Anda **menghapus** sebuah resource dari file `.bicep`, resource lama di Azure **tidak ikut terhapus**.
   - Dengan **Azure Deployment Stacks (`az stack group create`)**, Azure melacak seluruh resource milik stack tersebut (seperti state Terraform!). Jika resource dihapus dari kode Bicep, Deployment Stack bisa otomatis menghapusnya (`--action-on-unmanage deleteResources`) sekaligus memasang **`--deny-settings-mode denyWriteAndDelete`** agar tidak ada yang bisa mengutak-atik resource lewat Portal Azure (*anti-drift!*).

---

## 5. Cheatsheet Lengkap CLI (`az bicep` & `az deployment` & `az stack`)

```bash
# --- Instalasi & Utilitas Bicep ---
az bicep install                                # Install Bicep CLI via Azure CLI
az bicep upgrade                                # Upgrade ke versi terbaru
az bicep version                                # Cek versi
az bicep lint --file main.bicep                 # Jalankan built-in linter
az bicep format --file main.bicep               # Rapikan format kode Bicep
az bicep build --file main.bicep                # Compile Bicep -> ARM JSON (main.json)
az bicep decompile --file legacy-arm.json       # Konversi ARM JSON lama -> Bicep!

# --- Preview Perubahan (Setara `terraform plan`) ---
az deployment group what-if \
  --resource-group rg-demo-dev \
  --template-file main.bicep \
  --parameters dev.bicepparam

# --- Deploy Standar ---
az deployment group create \
  --name deploy-demo-dev \
  --resource-group rg-demo-dev \
  --template-file main.bicep \
  --parameters dev.bicepparam

# --- Deploy dengan Deployment Stacks (Direkomendasikan di Produksi!) ---
az stack group create \
  --name stack-demo-prod \
  --resource-group rg-demo-prod \
  --template-file main.bicep \
  --parameters prod.bicepparam \
  --action-on-unmanage deleteResources \
  --deny-settings-mode denyWriteAndDelete

# Hapus seluruh resource milik Deployment Stack
az stack group delete \
  --name stack-demo-prod \
  --resource-group rg-demo-prod \
  --action-on-unmanage deleteResources

# --- Private Registry (ACR) ---
az bicep publish \
  --file modules/network.bicep \
  --target br:myacr.azurecr.io/bicep/network:v1.0.0
```

---

## 6. Use Case CI/CD (GitHub Actions OIDC) & Security/Linting (PSRule, Trivy, Checkov)

### Tool Security & Linting Open-Source untuk Bicep
- **Built-in Bicep Linter (`az bicep lint`)**: Dikonfigurasi via `bicepconfig.json` (cek unused params, hardcoded secrets, secure defaults).
- **PSRule for Azure** *(Open-Source, Microsoft)*: 400+ aturan Well-Architected Framework & keamanan khusus Azure Bicep/ARM!
- **Trivy** (`trivy config .`) & **Checkov** (`checkov -d . --framework bicep`): Mendukung pemindaian file `.bicep` secara native untuk VA/misconfiguration!

### Contoh GitHub Actions untuk Azure Bicep (OIDC + Lint + Trivy + What-If + Deploy)
```yaml
name: Azure Bicep CI/CD

on:
  pull_request:
    branches: [main]
  push:
    branches: [main]

permissions:
  id-token: write
  contents: read

jobs:
  lint-and-scan:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Lint Bicep
        run: az bicep lint --file main.bicep
      - name: Trivy VA Scan
        uses: aquasecurity/trivy-action@0.28.0
        with:
          scan-type: config
          scan-ref: .
          severity: HIGH,CRITICAL
          exit-code: "1"

  deploy:
    needs: lint-and-scan
    runs-on: ubuntu-latest
    environment: production
    steps:
      - uses: actions/checkout@v4
      - name: Azure Login (OIDC)
        uses: azure/login@v2
        with:
          client-id: ${{ secrets.AZURE_CLIENT_ID }}
          tenant-id: ${{ secrets.AZURE_TENANT_ID }}
          subscription-id: ${{ secrets.AZURE_SUBSCRIPTION_ID }}

      - name: What-If Preview (PR)
        if: github.event_name == 'pull_request'
        run: |
          az deployment group what-if \
            --resource-group rg-demo-prod \
            --template-file main.bicep \
            --parameters prod.bicepparam

      - name: Deploy Stack (Main)
        if: github.ref == 'refs/heads/main' && github.event_name == 'push'
        run: |
          az stack group create \
            --name stack-demo-prod \
            --resource-group rg-demo-prod \
            --template-file main.bicep \
            --parameters prod.bicepparam \
            --action-on-unmanage detachAll \
            --deny-settings-mode none \
            --yes
```

---

## 7. Perbandingan Azure Bicep vs ARM JSON vs Terraform vs OpenTofu vs CloudFormation

| Dimensi | Azure Bicep | ARM JSON | Terraform / OpenTofu | AWS CloudFormation |
| :--- | :--- | :--- | :--- | :--- |
| **Cloud Target** | **Khusus Azure** | Khusus Azure | **Multi-Cloud & On-Prem** | Khusus AWS |
| **Keterbacaan Sintaks** | Sangat bersih & ringkas | Sangat verbose (JSON) | Sangat bersih (HCL) | Cukup verbose (YAML/JSON) |
| **Manajemen State** | **Managed oleh ARM** (+ Deployment Stacks) | Managed oleh ARM | Remote Backend (S3/Blob/GCS) | **Managed oleh AWS** |
| **Day-0 Azure Feature Support** | **Ya (100% langsung!)** | Ya | Terkadang tertunda menunggu update provider `azurerm` (atau pakai `azapi`) | N/A (AWS only) |
| **Anti-Drift / Portal Lock** | **Ya (Deployment Stacks Deny Settings!)** | Tidak | Deteksi & remediate saat `apply` | Drift detection saja |
| **Preview Perubahan** | `what-if` (terkadang ada *noise* minor) | `what-if` | `plan` (sangat presisi) | Change Sets (sangat presisi) |
| **Kapan Pilih Bicep?** | Organisasi **100% Azure-only**, ingin Day-0 support, nol beban kelola state, dan native integrasi Azure DevOps/ACR. | Hindari untuk proyek baru (decompile ke Bicep). | Multi-cloud / hybrid / butuh ekosistem provider luas (Cloudflare, K8s, Datadog, dll.). | Organisasi 100% AWS-only. |

---

## 8. Troubleshooting Masalah Umum Azure Bicep

- **`RoleAssignmentExists` / GUID tidak deterministik**: Nama `Microsoft.Authorization/roleAssignments` wajib berupa UUID deterministik yang dibuat dengan fungsi **`guid(resourceGroup().id, principalId, roleDefinitionId)`** (jangan pakai string acak atau `newGuid()` yang berubah setiap deploy!).
- **`InvalidTemplateDeployment` (Quota / SKU tidak tersedia di region)**: Cek ketersediaan VM size di region target: `az vm list-skus --location southeastasia --size Standard_B --output table`.
- **`What-If` menampilkan *noise* (perubahan palsu pada properti default ARM)**: Ini keterbatasan umum ARM `what-if`; periksa bagian `Modify` dengan fokus pada properti yang memang Anda ubah, atau gunakan API version terbaru pada resource.
- **Lupa menentukan `targetScope`**: Jika ingin membuat **Resource Group** itu sendiri dari Bicep, Anda wajib menambahkan `targetScope = 'subscription'` di baris pertama lalu deploy dengan `az deployment sub create`.
- **Error `AuthorizationFailed` saat buat Role Assignment**: Service Principal / Managed Identity CI/CD yang menjalankan Bicep butuh role **User Access Administrator** (atau **Role Based Access Control Administrator** yang lebih *least-privilege*) pada scope target, bukan hanya `Contributor`.
