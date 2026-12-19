# 🛡️ Azure Infrastructure Sentinel — Terraform Edition

<div align="center">

[![Terraform CI](https://github.com/ApepC/azure-sentinel-terraform/actions/workflows/terraform.yml/badge.svg)](https://github.com/ApepC/azure-sentinel-terraform/actions/workflows/terraform.yml)
![Terraform](https://img.shields.io/badge/Terraform-1.6+-7B42BC?style=for-the-badge&logo=terraform&logoColor=white)
![Azure](https://img.shields.io/badge/Azure-0078D4?style=for-the-badge&logo=microsoftazure&logoColor=white)
![GitHub Actions](https://img.shields.io/badge/GitHub_Actions-CI%2FCD-2088FF?style=for-the-badge&logo=githubactions&logoColor=white)
![AZ-104](https://img.shields.io/badge/AZ--104-Certified-0078D4?style=for-the-badge&logo=microsoft&logoColor=white)
![Terraform Associate](https://img.shields.io/badge/Terraform_Associate-2023--2025-7B42BC?style=for-the-badge&logo=terraform&logoColor=white)

**Azure infrastructure as code with Terraform modules, remote state and a CI pipeline.**  
A portfolio project and the Terraform counterpart to the [Bicep edition](https://github.com/ApepC/azure-sentinel): the same core design, plus Microsoft Sentinel onboarding and remote state.

[Quick Start](#-quick-start) · [Architecture](#-architecture) · [Module Docs](#-modules) · [CI/CD](#-cicd-pipeline)

</div>

---

## 📋 What This Project Demonstrates

| Skill Domain | Coverage |
|---|---|
| **AZ-104: Networking** | Hub VNet, 5 subnets, tiered NSGs, service endpoints, Bastion-ready |
| **AZ-104: Storage** | Secure Storage Account — HTTPS-only, no public blob, TLS 1.2, VNet rules, GRS for prod |
| **AZ-104: Key Vault** | RBAC auth, soft delete, purge protection (prod), network ACLs |
| **AZ-104: Compute** | Ubuntu 22.04, Trusted Launch, SSH-key sign-in, managed identity, Azure Monitor Agent, auto-shutdown |
| **AZ-104: Monitoring** | Log Analytics workspace, diagnostic settings on blob storage and Key Vault, VM logs through Azure Monitor Agent, Microsoft Sentinel onboarding |
| **Terraform Associate** | Modules, remote state, variables/outputs, `count` meta-argument, `validation`, provider features |

---

## 🏗️ Architecture

```
┌──────────────────────────────────────────────────────────────────┐
│                    Azure Resource Group                          │
│                                                                  │
│   ┌─────────────────────────────────────────────────────────┐   │
│   │              Virtual Network (10.0.0.0/16)              │   │
│   │                                                         │   │
│   │  ┌─────────────┐  ┌─────────────┐  ┌───────────────┐  │   │
│   │  │  snet-front │  │ snet-backend│  │   snet-data   │  │   │
│   │  │ 10.0.1.0/24 │  │ 10.0.2.0/24│  │ 10.0.3.0/24   │  │   │
│   │  │  NSG: 443✅  │  │ NSG: 8080  │  │ NSG: 1433     │  │   │
│   │  │  NSG: 80 ✅  │  │  from front│  │  from backend │  │   │
│   │  │  SvcEndpoint │  │  KV Endpt  │  │  SQL+Storage  │  │   │
│   │  └─────────────┘  └─────────────┘  └───────────────┘  │   │
│   │                                                         │   │
│   │  ┌──────────────────┐  ┌──────────────────────────┐   │   │
│   │  │  snet-management │  │   AzureBastionSubnet     │   │   │
│   │  │  10.0.4.0/24     │  │   10.0.5.0/26            │   │   │
│   │  │  NSG: SSH/RDP    │  │   (Bastion host ready)   │   │   │
│   │  │  admin IP only   │  │                          │   │   │
│   │  └──────────────────┘  └──────────────────────────┘   │   │
│   └─────────────────────────────────────────────────────────┘   │
│                                                                  │
│   ┌──────────────┐  ┌──────────────┐  ┌──────────────────────┐ │
│   │ Storage Acct │  │  Key Vault   │  │  Log Analytics       │ │
│   │ HTTPS-only   │  │  RBAC auth   │  │  Workspace           │ │
│   │ No pub blob  │  │  Soft delete │  │  30/90-day retain    │ │
│   │ TLS 1.2+     │  │  VNet locked │  │  All diag routed     │ │
│   │ LRS/GRS*     │  │  Purge prot* │  │  here                │ │
│   └──────────────┘  └──────────────┘  └──────────────────────┘ │
│                          *prod only                              │
└──────────────────────────────────────────────────────────────────┘

Terraform State → Azure Blob Storage (remote backend)
CI/CD          → GitHub Actions (validate → plan → apply → destroy)
```

---

## 📦 Modules

```
azure-sentinel-terraform/
├── main.tf                          # Root: orchestrates all modules
├── variables.tf                     # All input variables with validation
├── outputs.tf                       # All root outputs
├── modules/
│   ├── vnet/                        # VNet, 5 subnets, 4 NSGs, associations
│   ├── storage/                     # Storage Account + diagnostic settings
│   ├── keyvault/                    # Key Vault + RBAC + diagnostic settings
│   ├── vm/                          # Linux VM + Azure Monitor Agent + auto-shutdown
│   └── monitoring/                  # Log Analytics Workspace
├── environments/
│   └── dev/
│       └── terraform.tfvars.example # Dev environment variable values
├── scripts/
│   └── bootstrap-state.sh           # One-time remote state backend setup
└── .github/workflows/
    └── terraform.yml                # CI: fmt + validate; manual: plan → apply, destroy
```

### Module Dependency Graph

```
monitoring  ←──────────────────────────────────┐
    ↑                                           │
   vnet                                         │
    ↑           ↑           ↑                   │
 storage    keyvault       vm ──────────────────┘
```

---

## 🚀 Quick Start

### Prerequisites

```bash
terraform --version   # 1.6+
az --version          # Azure CLI 2.50+
az login

# The azurerm 4.x provider needs the subscription ID:
export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)
```

### 1. Bootstrap Remote State (one-time)

```bash
chmod +x scripts/bootstrap-state.sh
./scripts/bootstrap-state.sh

# It prints the resource group and storage account names to use in step 3
```

### 2. Configure Variables

```bash
cp environments/dev/terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` and replace `YOUR_IP/32` with your actual IP:

```bash
# Find your IP:
curl ifconfig.me
```

> ⚠️ `terraform.tfvars` is in `.gitignore` — it will never be committed.

### 3. Initialize

Pass the names from step 1 to the `azurerm` backend:

```bash
terraform init \
  -backend-config="resource_group_name=rg-tfstate" \
  -backend-config="storage_account_name=<STORAGE_ACCOUNT_FROM_STEP_1>" \
  -backend-config="container_name=tfstate" \
  -backend-config="key=sentinel.tfstate" \
  -backend-config="use_azuread_auth=true"
```

### 4. Plan (dry run)

```bash
terraform plan
```

### 5. Apply

```bash
terraform apply
```

Type `yes` when prompted. To also deploy the VM, set `deploy_vm = true` and `admin_ssh_public_key` in `terraform.tfvars`.

### 6. Destroy (avoid charges)

```bash
terraform destroy
```

---

## ⚙️ CI/CD Pipeline

The GitHub Actions workflow (`terraform.yml`) has two parts:

- **On every push and pull request:** `terraform fmt -check`, `terraform init -backend=false`
  and `terraform validate`. This needs no Azure account.
- **Started by hand from the Actions tab:** choose `plan`, `apply` (plan, then apply that
  saved plan) or `destroy` (dev only, behind an approval environment).

### GitHub Secrets Required (manual jobs only)

| Secret | Description |
|---|---|
| `ARM_CLIENT_ID` | Service principal App ID |
| `ARM_CLIENT_SECRET` | Service principal secret |
| `ARM_SUBSCRIPTION_ID` | Your Azure subscription ID |
| `ARM_TENANT_ID` | Your Azure tenant ID |
| `TF_BACKEND_STORAGE_ACCOUNT` | State storage account name from `bootstrap-state.sh` |
| `ADMIN_CIDR` | Your IP (e.g. `203.0.113.5/32`) |
| `VM_SSH_PUBLIC_KEY` | Your SSH public key (if deploying the VM) |

### Create Service Principal

```bash
az ad sp create-for-rbac \
  --name "sp-sentinel-terraform" \
  --role "Contributor" \
  --scopes "/subscriptions/$(az account show --query id -o tsv)"

# Add each output value as a GitHub secret:
# appId       → ARM_CLIENT_ID
# password    → ARM_CLIENT_SECRET
# tenant      → ARM_TENANT_ID
```

---

## 🔑 Key Terraform Concepts Demonstrated

**Module Architecture**
- Five reusable child modules, each self-contained with `variables.tf`, `main.tf`, `outputs.tf`
- Root module orchestrates dependencies via output references (`module.vnet.subnet_ids`)
- Module `count` meta-argument for conditional VM deployment

**Variables & Validation**
- `validation` blocks with `cidrhost()` and `contains()` for input safety
- `default` values with environment-appropriate overrides

**State Management**
- Remote state backend in Azure Blob Storage (encrypted at rest)
- State locking via Azure Blob lease (prevents concurrent applies)
- Bootstrap script for one-time backend provisioning

**Provider Configuration**
- `azurerm` provider features block with environment-aware purge/delete settings
- `random_string` for globally unique resource name suffixes
- `data "azurerm_client_config"` for dynamic tenant ID resolution

**Outputs**
- Structured outputs at both module and root level
- Null-safe conditional output for optional VM (`var.deploy_vm ? ... : null`)

---

## 💰 Estimated Cost (Dev, No VM)

| Resource | SKU | Est. Monthly |
|---|---|---|
| VNet + NSGs | Free | $0.00 |
| Storage Account | Standard_LRS | ~$0.02 |
| Key Vault | Standard | ~$0.03 |
| Log Analytics | Pay-per-GB | ~$0.00 |
| Remote State Storage | Standard_LRS | ~$0.01 |
| **Total** | | **< $1/month** |

> Adding the VM costs ~$30–40/month for `Standard_B2s`. Auto-shutdown at 23:00 UTC is configured.

---

## 🔄 Bicep vs Terraform

| | [Bicep Edition](https://github.com/ApepC/azure-sentinel) | Terraform Edition |
|---|---|---|
| **Language** | Bicep (Azure-native DSL) | HCL (cloud-agnostic) |
| **State** | Managed by Azure | Remote in Blob Storage |
| **Modules** | Bicep modules | Terraform modules |
| **Plan** | `what-if` | `terraform plan` |
| **Provider** | Always Azure | Azure via `azurerm` |
| **Portability** | Azure only | Multi-cloud capable |
| **AZ-104 relevance** | Native ARM alignment | Industry-standard IaC |

Both deploy the same core design. The Bicep edition uses Azure's native language; this edition uses Terraform, which also works across clouds.

---

## 📜 License

[MIT](LICENSE) — use freely, attribution appreciated.

---

<div align="center">

Built by **ApepC** | AZ-104 Certified · Terraform Associate (2023–2025)  
 [Bicep Edition](https://github.com/ApepC/azure-sentinel)

</div>
