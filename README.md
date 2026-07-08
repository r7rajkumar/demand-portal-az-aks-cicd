# Self-Service Demand Portal — Infrastructure & CI/CD

Full project: Terraform bootstrap + environment stacks (dev/sit/prod), Helm chart, and
two Azure DevOps pipelines (infra + application) with build/test/scan gates and zero
stored cloud credentials.

## Repo layout

```
terraform/
  bootstrap/        # one-time per subscription: remote state storage + pipeline bootstrap identity
  modules/          # networking, aks, acr, postgresql, keyvault, identity
  environments/     # dev, sit, prod — wires modules with env-specific sizing
helm/demandportal/  # one chart, values-dev.yaml / values-sit.yaml / values-prod.yaml
app/
  backend/          # FastAPI + unit tests + Dockerfile
  frontend/         # React/Vite + Vitest + Dockerfile
pipelines/
  azure-pipelines-infra.yml   # Terraform plan/apply: dev → sit → prod
  azure-pipelines-app.yml     # build, test, scan, Helm deploy: dev → sit → prod
  templates/                  # reusable step templates
```

## Complete CI/CD flow

The diagrams below show the full lifecycle: one-time bootstrap, Azure DevOps setup,
infrastructure provisioning, and application build/deploy with gates and promotions.

### High-level lifecycle

```mermaid
flowchart LR
  subgraph once [One-time setup]
    B0[Bootstrap Terraform] --> ADO[Azure DevOps config]
  end

  subgraph cicd [Recurring CI/CD on main]
    INF[Infra pipeline] --> APP[App pipeline]
  end

  subgraph targets [Azure environments]
    DEV[Dev]
    SIT[SIT]
    PRD[Prod]
  end

  once --> cicd
  INF --> DEV --> SIT --> PRD
  APP --> DEV
  APP --> SIT
  APP --> PRD
```

| Phase | Trigger | Pipeline / tool | Dev | SIT | Prod |
|-------|---------|-----------------|-----|-----|------|
| 0 Bootstrap | Manual | `terraform/bootstrap` | Once per sub | Once per sub | Once per sub |
| 1 ADO setup | Manual | Portal / CLI | Service connection + Environment | Same | Same + approval |
| 2 Infra | `terraform/*` on `main` | `azure-pipelines-infra.yml` | Auto apply | Auto after Dev | Manual approval |
| 3 App | `app/*`, `helm/*` on `main` | `azure-pipelines-app.yml` | Auto deploy | Auto after Dev | Manual approval |

---


### Infra pipeline stage detail

Sequential promotion — each environment must succeed before the next begins.

```mermaid
flowchart LR
  subgraph infra ["azure-pipelines-infra.yml"]
    direction LR
    P1[PlanDev] --> A1[ApplyDev]
    A1 --> P2[PlanSit]
    P2 --> A2[ApplySit]
    A2 --> P3[PlanProd]
    P3 --> G1{{Approval}}
    G1 --> A3[ApplyProd]
  end

  A1 -.-> R1[AKS · ACR · Postgres · KV · identities]
  A2 -.-> R2[AKS · ACR · Postgres · KV · identities]
  A3 -.-> R3[AKS · ACR · Postgres · KV · identities<br/>HA + geo backup + Standard SKU]
```

| Stage | Service connection | ADO Environment | Gate |
|-------|-------------------|-----------------|------|
| PlanDev / ApplyDev | `sc-demandportal-dev-workload-identity` | `demandportal-dev` | None |
| PlanSit / ApplySit | `sc-demandportal-sit-workload-identity` | `demandportal-sit` | Depends on Dev |
| PlanProd / ApplyProd | `sc-demandportal-prod-workload-identity` | `demandportal-prod` | Manual approval |

Terraform steps per stage: `init` → `fmt -check` → `validate` → `plan` (publish artifact) → `apply` (from saved plan).

---

### App pipeline stage detail

Build once in Dev, promote the **same image digest** to SIT and Prod.

```mermaid
flowchart TB
  subgraph ci ["CI — sequential steps (ubuntu-latest)"]
    S1[pytest · ruff · bandit]
    S2[vitest · eslint · build]
    S3[docker build api + web]
    S4[Trivy HIGH/CRITICAL]
    S5[push → acrdemandportaldev]
    S6[helm lint]
    S1 --> S2 --> S3 --> S4 --> S5 --> S6
  end

  subgraph dev ["DeployDev"]
    D1[helm upgrade --atomic]
    D2[rollout status + smoke test]
    D1 --> D2
  end

  subgraph sit ["DeploySit"]
    S1[acr import from dev]
    S2[helm upgrade --atomic]
    S3[smoke test]
    S1 --> S2 --> S3
  end

  subgraph prod ["DeployProd"]
    G{{Approval gate}}
    P1[acr import from dev]
    P2[helm upgrade --atomic]
    P3[smoke test]
    G --> P1 --> P2 --> P3
  end

  B4 --> D1
  D2 --> S1
  S3 --> G
```

| Stage | Images | ACR | Helm values | Gate |
|-------|--------|-----|-------------|------|
| CI | Build `demandportal-api` + `demandportal-web` | Push to `acrdemandportaldev` only | Lint `values-dev.yaml` | Tests + SAST + Trivy |
| DeployDev | Use Dev ACR tag `$(Build.SourceVersion)` | `acrdemandportaldev` | `values-dev.yaml` | None |
| DeploySit | Import digest from Dev — no rebuild | `acrdemandportalsit` | `values-sit.yaml` | Depends on DeployDev |
| DeployProd | Import digest from Dev — no rebuild | `acrdemandportalprod` | `values-prod.yaml` | Manual approval |

---

### Authentication flow (Workload Identity Federation)

Every `AzureCLI@2` task authenticates at runtime via OIDC — no client secrets stored
in Azure DevOps or pipeline variables.

```mermaid
sequenceDiagram
  participant Dev as Developer / Pipeline
  participant ADO as Azure DevOps
  participant Entra as Microsoft Entra ID
  participant Azure as Azure Resource Manager
  participant AKS as AKS / ACR / Storage

  Note over Dev,AKS: Bootstrap (first run)
  Dev->>Azure: terraform/bootstrap apply
  Azure-->>Dev: bootstrap MI + federated credential

  Note over Dev,AKS: Pipeline run (every deploy)
  Dev->>ADO: Trigger pipeline stage
  ADO->>Entra: Request OIDC token<br/>issuer: vstoken.dev.azure.com
  Entra-->>ADO: JWT with service connection subject
  ADO->>Entra: Federated token exchange<br/>audience: api://AzureADTokenExchange
  Entra-->>ADO: Azure access token for MI
  ADO->>Azure: az cli / terraform / helm / kubectl
  Azure->>AKS: Authenticated operations<br/>ACR push · TF state · AKS deploy
```

| Identity | Created by | Used for |
|----------|------------|----------|
| `mi-demandportal-pipeline-bootstrap-<env>` | Bootstrap Terraform | First pipeline runs + service connection setup |
| `mi-demandportal-pipeline-<env>` | Infra Terraform (`modules/identity`) | Day-2 pipeline: Terraform, ACR, AKS, Helm |
| `mi-demandportal-workload-<env>` | Infra Terraform (`modules/identity`) | Pod → Key Vault via Workload Identity |

---

## Prerequisites

| Tool | Version | Purpose |
|------|---------|---------|
| Terraform | >= 1.7 | Bootstrap + environment stacks |
| Azure CLI | >= 2.50 | Login, subscription selection, local applies |
| Helm | >= 3.14 | Chart lint and local deploy tests |
| Python | 3.12 | Backend unit tests |
| Node.js | 20.x | Frontend unit tests |
| Docker | latest | Local image builds (optional) |

Azure access: **Owner** (or **Contributor + User Access Administrator**) on each
subscription for bootstrap; **Contributor** on environment resource groups for day-2.

---

## Phase 0 — Bootstrap (Terraform)

Bootstrap replaces manual Portal/CLI steps for remote state storage. See
[`terraform/bootstrap/README.md`](terraform/bootstrap/README.md) for full detail.

### Quick reference — Dev

```bash
az login
az account set --subscription "<dev-subscription-id>"

cd terraform/bootstrap
cp terraform.tfvars.dev.example terraform.tfvars.dev
# Set your Azure DevOps OIDC values

terraform init
terraform apply -var-file=terraform.tfvars.dev -state=terraform-dev.tfstate
terraform output pipeline_bootstrap_identity_client_id
```

### Quick reference — SIT

Same subscription as Dev — only create the SIT bootstrap identity (shared storage already exists):

```bash
cd terraform/bootstrap
cp terraform.tfvars.sit.example terraform.tfvars.sit
# create_shared_infrastructure = false (default in example)

terraform apply -var-file=terraform.tfvars.sit -state=terraform-sit.tfstate
terraform output pipeline_bootstrap_identity_client_id
```

### Quick reference — Prod

```bash
az account set --subscription "<prod-subscription-id>"

cd terraform/bootstrap
cp terraform.tfvars.prod.example terraform.tfvars.prod

terraform plan -var-file=terraform.tfvars.prod -state=terraform-prod.tfstate
terraform apply -var-file=terraform.tfvars.prod -state=terraform-prod.tfstate
terraform output pipeline_bootstrap_identity_client_id
```

### Bootstrap outputs to record

| Output | Used for |
|--------|----------|
| `storage_account_name` | Must match `environments/<env>/backend.tf` |
| `pipeline_bootstrap_identity_client_id` | Azure DevOps service connection (first run) |
| `state_blob_key` | e.g. `dev.terraform.tfstate` — must match `backend.tf` `key` |

**Separate subscriptions:** use a unique `storage_account_name` per subscription
(e.g. `sademandportaltfstatedev`) and update the matching `backend.tf`.

---

## Phase 1 — Azure DevOps project setup

### 1. Create project and push repo

Create the `DemandPortal` Azure DevOps project and push this repository.

### 2. Create Workload Identity Federation service connections

Create **one per environment**, named exactly as referenced in the pipelines:

| Environment | Service connection name | Client ID source |
|-------------|---------------------------|------------------|
| Dev | `sc-demandportal-dev-workload-identity` | Bootstrap output (first run) |
| SIT | `sc-demandportal-sit-workload-identity` | Bootstrap output (first run) |
| Prod | `sc-demandportal-prod-workload-identity` | Bootstrap output (first run) |

**Azure DevOps:** Project Settings → Service connections → New → Azure Resource Manager
→ Workload Identity federation (manual). Use the bootstrap managed identity client ID
and your subscription/tenant.

After the first infra apply, the long-lived identity
`mi-demandportal-pipeline-<env>` is created in `rg-demandportal-<env>`. You may switch
the service connection to that client ID (from `terraform output pipeline_identity_client_id`).

### 3. Configure Azure DevOps Environments

Project Settings → Environments → create:

- `demandportal-dev` — no approval
- `demandportal-sit` — optional approval
- `demandportal-prod` — **required** manual approval check

### 4. Populate `terraform.tfvars` per environment

```bash
cp terraform/environments/dev/terraform.tfvars.example terraform/environments/dev/terraform.tfvars
cp terraform/environments/sit/terraform.tfvars.example terraform/environments/sit/terraform.tfvars
cp terraform/environments/prod/terraform.tfvars.example terraform/environments/prod/terraform.tfvars
```

Fill in `azdo_oidc_issuer_url` and `azdo_service_connection_subject` for each file.
These files are gitignored.

---

## Phase 2 — Deploy infrastructure

### Option A — Azure DevOps pipeline (recommended)

1. Import `pipelines/azure-pipelines-infra.yml` as a new pipeline.
2. Ensure service connections and Environments exist (Phase 1).
3. Commit `terraform.tfvars` to a secure location **or** use Azure DevOps variable groups /
   Key Vault task to inject values (current pipeline expects `terraform.tfvars` on the agent).
4. Run the pipeline on `main`. Order: **Dev → SIT → Prod** (prod waits for approval).

Uses **Microsoft-hosted** `ubuntu-latest` agents; stages run sequentially (one at a time).

### Option B — Local Terraform (dev/test)

```bash
az login
az account set --subscription "<dev-subscription-id>"

cd terraform/environments/dev
terraform init
terraform validate
terraform plan -var-file=terraform.tfvars
terraform apply -var-file=terraform.tfvars
```

Repeat for `sit` and `prod` with the correct subscription and tfvars.

### What each environment creates

| Resource | Dev | SIT | Prod |
|----------|-----|-----|------|
| Resource group | `rg-demandportal-dev` | `rg-demandportal-sit` | `rg-demandportal-prod` |
| AKS | `aks-demandportal-dev` (Free tier) | `aks-demandportal-sit` | `aks-demandportal-prod` (Standard SLA) |
| ACR | `acrdemandportaldev` | `acrdemandportalsit` | `acrdemandportalprod` |
| PostgreSQL | Burstable B1ms | Burstable B2s | GP + HA + geo backup |
| Key Vault | Per-env secrets | Per-env | Per-env |
| Identities | Workload + pipeline MI | Same pattern | Same pattern |

### Verify infra deployment

```bash
# After apply — Dev example
az aks show -g rg-demandportal-dev -n aks-demandportal-dev --query powerState -o tsv
az acr show -g rg-demandportal-dev -n acrdemandportaldev --query loginServer -o tsv
cd terraform/environments/dev && terraform output
```

---

## Phase 3 — Deploy application

### Run app pipeline

1. Import `pipelines/azure-pipelines-app.yml`.
2. Run on `main` after infra pipeline succeeds for that environment.

Both app and infra pipelines use **Microsoft-hosted** `ubuntu-latest` agents (one job at a
time — no parallel CI jobs, compatible with single parallel job org limits).

**CI stage:** sequential steps — backend tests, frontend tests, Docker build, Trivy scan
(fails on HIGH/CRITICAL), push to Dev ACR, Helm lint.

**Deploy stages:** atomic Helm upgrade per environment; SIT/Prod import the **same image
digest** from Dev ACR (immutable promotion).

### Local app testing (without pipeline)

```bash
# Backend
cd app/backend
pip install -r requirements.txt -r requirements-dev.txt
ruff check main.py
bandit -r main.py
pytest tests/ -v

# Frontend
cd app/frontend
npm install
npm run lint
npm test
npm run build

# Helm lint
helm lint helm/demandportal -f helm/demandportal/values-dev.yaml
```

### Local deploy to Dev AKS (optional)

Use the app pipeline to build and push images (linux/amd64 on hosted agents). For a
manual deploy with an existing tag:

```bash
az aks get-credentials -g rg-demandportal-dev -n aks-demandportal-dev --overwrite-existing

helm upgrade --install demandportal helm/demandportal \
  -f helm/demandportal/values-dev.yaml \
  --namespace demandportal --create-namespace \
  --set image.tag=<commit-sha> --atomic
```

### Verify app deployment

```bash
kubectl get pods -n demandportal
kubectl rollout status deployment/demandportal-dev-backend -n demandportal
kubectl run curl-test --rm -i --restart=Never --image=curlimages/curl:8.8.0 -n demandportal -- \
  curl -sf http://demandportal-dev-backend/health/ready
```

---

## Full runbook checklist

### Dev (first environment)

- [ ] `az login` + select Dev subscription
- [ ] Bootstrap: `terraform/bootstrap` apply with `environment=dev`
- [ ] Create `sc-demandportal-dev-workload-identity` service connection
- [ ] Create `demandportal-dev` Environment
- [ ] Copy and fill `terraform/environments/dev/terraform.tfvars`
- [ ] Infra: local apply **or** run infra pipeline Dev stages
- [ ] App: run app pipeline through Deploy Dev
- [ ] Smoke test `/health/ready`

### SIT

- [ ] Select SIT subscription (if separate)
- [ ] Bootstrap with `environment=sit` (update storage name if separate sub)
- [ ] Create `sc-demandportal-sit-workload-identity`
- [ ] Create `demandportal-sit` Environment
- [ ] Fill `terraform/environments/sit/terraform.tfvars`
- [ ] Infra pipeline: SIT stages (after Dev succeeds)
- [ ] App pipeline: Deploy SIT (promotes Dev image)
- [ ] Smoke test on SIT

### Prod

- [ ] Select Prod subscription
- [ ] Bootstrap with `environment=prod`
- [ ] Create `sc-demandportal-prod-workload-identity`
- [ ] Create `demandportal-prod` Environment **with approval gate**
- [ ] Fill `terraform/environments/prod/terraform.tfvars`
- [ ] Infra pipeline: Prod stages (approve apply)
- [ ] App pipeline: Deploy Prod (approve release)
- [ ] Smoke test on Prod

---

## Design decisions

- **Terraform bootstrap with local state** — remote state storage cannot manage itself;
  `terraform/bootstrap` uses local state and provisions the `azurerm` backend used by
  environment stacks.
- **Azure AD auth for state** — environment backends use `use_azuread_auth = true` (no
  keys in pipeline); bootstrap storage account keeps keys enabled only for azurerm
  provider health checks during apply.
- **Build once, promote everywhere** — app pipeline builds and Trivy-scans once in Dev,
  then `az acr import` promotes the same digest to SIT and Prod.
- **`--atomic` Helm upgrades** — failed rollouts auto-rollback in every environment.
- **Zero stored cloud credentials** — Workload Identity Federation (OIDC) for all
  `AzureCLI@2` tasks.
- **Environment-specific hardening** — Prod uses Standard AKS SKU, zone-redundant nodes,
  PostgreSQL HA + geo-redundant backups; Dev/SIT stay cost-optimized.
- **NetworkPolicy default-deny** — backend accepts ingress only from frontend; egress
  limited to HTTPS, Postgres, and DNS.

## Local validation (already verified in sandbox)

- All `.tf` files are syntactically valid — run `terraform validate` per environment locally.
- Backend: **5/5** unit tests pass, Ruff clean, Bandit zero issues.
- Frontend: Vitest + ESLint + production build pass.
- Run `helm lint helm/demandportal -f helm/demandportal/values-dev.yaml` before first deploy.

