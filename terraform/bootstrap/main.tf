data "azurerm_client_config" "current" {}

data "azurerm_subscription" "current" {}

locals {
  state_blob_key = coalesce(var.state_blob_key, "${var.environment}.terraform.tfstate")

  tags = merge(var.tags, {
    environment = var.environment
  })

  create_pipeline_identity = var.create_pipeline_bootstrap_identity

  pipeline_identity_ready = (
    local.create_pipeline_identity &&
    var.azdo_oidc_issuer_url != "" &&
    var.azdo_service_connection_subject != ""
  )

  tfstate_rg_name     = var.create_shared_infrastructure ? azurerm_resource_group.tfstate[0].name : data.azurerm_resource_group.tfstate[0].name
  tfstate_rg_location = var.create_shared_infrastructure ? azurerm_resource_group.tfstate[0].location : data.azurerm_resource_group.tfstate[0].location
  tfstate_sa_id       = var.create_shared_infrastructure ? azurerm_storage_account.tfstate[0].id : data.azurerm_storage_account.tfstate[0].id
  tfstate_sa_name     = var.create_shared_infrastructure ? azurerm_storage_account.tfstate[0].name : data.azurerm_storage_account.tfstate[0].name
  tfstate_container   = var.container_name
}

# ── Shared state infrastructure (run once per subscription) ─────────────────

resource "azurerm_resource_group" "tfstate" {
  count = var.create_shared_infrastructure ? 1 : 0

  name     = var.resource_group_name
  location = var.location
  tags     = local.tags
}

data "azurerm_resource_group" "tfstate" {
  count = var.create_shared_infrastructure ? 0 : 1

  name = var.resource_group_name
}

resource "azurerm_storage_account" "tfstate" {
  count = var.create_shared_infrastructure ? 1 : 0

  name                     = var.storage_account_name
  resource_group_name      = azurerm_resource_group.tfstate[0].name
  location                 = azurerm_resource_group.tfstate[0].location
  account_tier             = "Standard"
  account_replication_type = "GRS"
  min_tls_version          = "TLS1_2"

  allow_nested_items_to_be_public = false
  # Keys must stay enabled while Terraform manages this account — the azurerm
  # provider polls blob availability via key-based auth during create/update.
  # Environment backends still use use_azuread_auth = true; pipelines never use keys.
  shared_access_key_enabled         = true
  infrastructure_encryption_enabled = true

  blob_properties {
    versioning_enabled  = true
    change_feed_enabled = true

    delete_retention_policy {
      days = 30
    }

    container_delete_retention_policy {
      days = 30
    }
  }

  tags = local.tags
}

data "azurerm_storage_account" "tfstate" {
  count = var.create_shared_infrastructure ? 0 : 1

  name                = var.storage_account_name
  resource_group_name = var.resource_group_name
}

resource "azurerm_storage_container" "tfstate" {
  count = var.create_shared_infrastructure ? 1 : 0

  name                  = var.container_name
  storage_account_name  = azurerm_storage_account.tfstate[0].name
  container_access_type = "private"
}

# ── Per-environment pipeline bootstrap identity ───────────────────────────────

resource "azurerm_user_assigned_identity" "pipeline_bootstrap" {
  count = local.create_pipeline_identity ? 1 : 0

  name                = "mi-demandportal-pipeline-bootstrap-${var.environment}"
  resource_group_name = local.tfstate_rg_name
  location            = local.tfstate_rg_location
  tags                = local.tags
}

resource "azurerm_federated_identity_credential" "pipeline_bootstrap" {
  count = local.pipeline_identity_ready ? 1 : 0

  name                = "fic-demandportal-pipeline-bootstrap-${var.environment}"
  resource_group_name = local.tfstate_rg_name
  parent_id           = azurerm_user_assigned_identity.pipeline_bootstrap[0].id
  audience            = ["api://AzureADTokenExchange"]
  issuer              = var.azdo_oidc_issuer_url
  subject             = var.azdo_service_connection_subject
}

resource "azurerm_role_assignment" "pipeline_bootstrap_storage" {
  count = local.create_pipeline_identity ? 1 : 0

  scope                = local.tfstate_sa_id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.pipeline_bootstrap[0].principal_id
}

resource "azurerm_role_assignment" "pipeline_bootstrap_contributor" {
  count = local.create_pipeline_identity && var.grant_subscription_contributor ? 1 : 0

  scope                = data.azurerm_subscription.current.id
  role_definition_name = "Contributor"
  principal_id         = azurerm_user_assigned_identity.pipeline_bootstrap[0].principal_id
}

# Granted once when shared infrastructure is created.
resource "azurerm_role_assignment" "operator_storage" {
  count = var.create_shared_infrastructure ? 1 : 0

  scope                = local.tfstate_sa_id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
}
