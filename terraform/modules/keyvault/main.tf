data "azurerm_client_config" "current" {}

resource "azurerm_key_vault" "this" {
  name                       = "kv-demandportal-${var.environment}"
  location                   = var.location
  resource_group_name        = var.resource_group_name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  soft_delete_retention_days = 7
  purge_protection_enabled   = var.environment == "prod" ? true : false
  enable_rbac_authorization  = true

  tags = var.tags
}

# Grant the app's workload identity read access to secrets
resource "azurerm_role_assignment" "workload_secrets_user" {
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = var.workload_identity_principal_id
}

# Grant the pipeline identity write access, needed for CI to rotate app secrets if required
resource "azurerm_role_assignment" "pipeline_secrets_officer" {
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = var.pipeline_identity_principal_id
}

# Grant the identity running Terraform permission to create secrets (RBAC-enabled vaults
# do not inherit subscription Owner/Contributor access to the secrets data plane).
resource "azurerm_role_assignment" "operator_secrets_officer" {
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "time_sleep" "wait_for_rbac" {
  depends_on = [
    azurerm_role_assignment.pipeline_secrets_officer,
    azurerm_role_assignment.operator_secrets_officer,
    azurerm_role_assignment.workload_secrets_user,
  ]

  create_duration = "60s"
}

resource "azurerm_key_vault_secret" "postgres_connection_string" {
  name         = "postgres-connection-string"
  value        = var.postgres_connection_string
  key_vault_id = azurerm_key_vault.this.id

  depends_on = [time_sleep.wait_for_rbac]
}

resource "random_password" "jwt_signing_key" {
  length  = 48
  special = false
}

resource "azurerm_key_vault_secret" "jwt_signing_key" {
  name         = "jwt-signing-key"
  value        = random_password.jwt_signing_key.result
  key_vault_id = azurerm_key_vault.this.id

  depends_on = [time_sleep.wait_for_rbac]
}
