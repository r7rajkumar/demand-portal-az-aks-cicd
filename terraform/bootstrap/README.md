# Terraform Bootstrap

One-time (per subscription) Terraform configuration that creates everything required
**before** the environment stacks in `terraform/environments/{dev,sit,prod}` can run.

Bootstrap uses **local state** (`terraform.tfstate` in this folder). It must never use
the remote `azurerm` backend it creates — that would be a chicken-and-egg dependency.

## What bootstrap creates

| Resource | Default name | Purpose |
|----------|--------------|---------|
| Resource group | `rg-demandportal-tfstate` | Hosts state storage and bootstrap identity |
| Storage account | `sademandportaltfstate` | Remote backend for environment Terraform |
| Blob container | `tfstate` | Holds `dev.terraform.tfstate`, `sit.terraform.tfstate`, `prod.terraform.tfstate` |
| Pipeline bootstrap MI | `mi-demandportal-pipeline-bootstrap-<env>` | First-run identity for Azure DevOps pipelines |
| Federated credential | `fic-demandportal-pipeline-bootstrap-<env>` | OIDC trust for Workload Identity Federation |
| RBAC | Storage Blob Data Contributor + Contributor | Lets pipeline read/write state and create infra |

Environment Terraform backends use **Azure AD only** (`use_azuread_auth = true` in each
`backend.tf`). Account keys remain enabled on the state storage account because the
azurerm provider requires key-based access for its data-plane health checks during
`apply` — pipelines and remote state access do not use those keys.

## Subscription layout options

### Option A — single subscription (simplest)

All three environments share one subscription and one storage account.

| Run | `create_shared_infrastructure` | Creates |
|-----|-------------------------------|---------|
| Dev | `true` (default) | RG + storage account + container + dev bootstrap MI |
| SIT | `false` | SIT bootstrap MI only (reuses existing storage) |
| Prod | `false` | Prod bootstrap MI only (reuses existing storage) |

Use a **separate state file** per environment (`terraform-dev.tfstate`, `terraform-sit.tfstate`, etc.).

State blobs in the shared container:

- `dev.terraform.tfstate`
- `sit.terraform.tfstate`
- `prod.terraform.tfstate`

### Option B — one subscription per environment (enterprise)

Run bootstrap **three times**, switching `az account set` before each run:

| Run | Subscription | `environment` | Suggested `storage_account_name` |
|-----|--------------|---------------|----------------------------------|
| 1 | Dev sub | `dev` | `sademandportaltfstatedev` |
| 2 | SIT sub | `sit` | `sademandportaltfstsit` |
| 3 | Prod sub | `prod` | `sademandportaltfstateprod` |

If you use non-default storage account names, update the matching
`terraform/environments/<env>/backend.tf` to match.

## Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform/install) >= 1.7
- [Azure CLI](https://learn.microsoft.com/en-us/cli/azure/install-azure-cli) >= 2.50
- Signed-in identity with **Owner** or **User Access Administrator + Contributor** on the target subscription
- Azure DevOps organization GUID (for federated credentials)

```bash
az login
az account set --subscription "<subscription-id-or-name>"
az account show --output table
```

## Run bootstrap — Dev

```bash
cd terraform/bootstrap

cp terraform.tfvars.dev.example terraform.tfvars.dev
# Edit azdo_oidc_issuer_url and azdo_service_connection_subject

terraform init
terraform plan -var-file=terraform.tfvars.dev -state=terraform-dev.tfstate
terraform apply -var-file=terraform.tfvars.dev -state=terraform-dev.tfstate

terraform output pipeline_bootstrap_identity_client_id
```

## Run bootstrap — SIT

**Same subscription as Dev** (your case — dev bootstrap already created the shared storage):

```bash
cd terraform/bootstrap

cp terraform.tfvars.sit.example terraform.tfvars.sit
# Edit environment = "sit", azdo_service_connection_subject for sc-demandportal-sit-workload-identity
# create_shared_infrastructure = false  (already set in the example)

terraform apply -var-file=terraform.tfvars.sit -state=terraform-sit.tfstate
terraform output pipeline_bootstrap_identity_client_id
```

**Separate SIT subscription** — set `create_shared_infrastructure = true` and a unique
`storage_account_name`, then `az account set` to the SIT subscription first.

## Run bootstrap — Prod

```bash
az account set --subscription "<prod-subscription-id>"

cp terraform.tfvars.prod.example terraform.tfvars.prod

terraform plan -var-file=terraform.tfvars.prod -state=terraform-prod.tfstate
terraform apply -var-file=terraform.tfvars.prod -state=terraform-prod.tfstate
terraform output pipeline_bootstrap_identity_client_id
```

## After bootstrap

1. Create the Azure DevOps **Workload Identity Federation** service connection using
   the `pipeline_bootstrap_identity_client_id` output.
2. Configure `terraform/environments/<env>/terraform.tfvars` (copy from `.example`).
3. Run environment Terraform locally or via pipeline (see root `README.md`).

After the **first successful infra apply**, the long-lived pipeline identity
(`mi-demandportal-pipeline-<env>` in `rg-demandportal-<env>`) is created. Update the
service connection to use that identity's client ID for day-2 operations, or keep the
bootstrap identity until you re-apply with the final federated credential subject.

## Troubleshooting

### `resource already exists` on second bootstrap run

Dev bootstrap already created `rg-demandportal-tfstate` and `sademandportaltfstate` in
the same subscription. A second apply with a new state file tries to recreate them.

**Fix:** use `create_shared_infrastructure = false` in `terraform.tfvars.sit` (or prod)
and the correct flag syntax:

```bash
# Wrong:  terraform apply -var=terraform.tfvars.sit
# Correct:
terraform apply -var-file=terraform.tfvars.sit -state=terraform-sit.tfstate
```

Copy from `terraform.tfvars.sit.example`, not the dev example.

### `403 KeyBasedAuthenticationNotPermitted` on storage account

This happens when a previous apply created the storage account with
`allowSharedKeyAccess: false` and then failed. The azurerm provider uses key-based
auth for data-plane health checks, so it cannot read or update the account until
keys are re-enabled.

**Fix** (run before `terraform apply`):

```bash
az storage account update \
  --name sademandportaltfstate \
  --resource-group rg-demandportal-tfstate \
  --allow-shared-key-access true
```

Verify:

```bash
az storage account show -g rg-demandportal-tfstate -n sademandportaltfstate \
  --query "{keys:allowSharedKeyAccess,provisioning:provisioningState}" -o table
# Keys should show True
```

Then re-apply:

```bash
terraform apply -var-file=terraform.tfvars.dev -state=terraform-dev.tfstate
```

If Terraform marks the storage account as **tainted**, it will destroy and recreate it
(same name). That is expected and safe on a first bootstrap — no environment state
files exist yet.

**Prevention:** keep `shared_access_key_enabled = true` in `main.tf`. Environment
backends still use `use_azuread_auth = true`; keys are not used by pipelines.

## Destroy (caution)

```bash
# Only when tearing down an environment permanently — deletes remote state storage!
terraform destroy -var-file=terraform.tfvars
```

Do **not** destroy bootstrap while environment Terraform still depends on the storage account.
