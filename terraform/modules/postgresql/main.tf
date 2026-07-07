resource "random_password" "admin" {
  length           = 24
  special          = true
  override_special = "_%@"
}

resource "azurerm_postgresql_flexible_server" "this" {
  name                = "psql-demandportal-${var.environment}"
  resource_group_name = var.resource_group_name
  location            = var.location

  delegated_subnet_id = var.postgres_subnet_id
  private_dns_zone_id = var.private_dns_zone_id

  administrator_login    = "psqladmin"
  administrator_password = random_password.admin.result

  sku_name   = var.sku_name
  storage_mb = var.storage_mb
  version    = var.postgres_version

  backup_retention_days         = var.backup_retention_days
  geo_redundant_backup_enabled  = var.geo_redundant_backup_enabled
  public_network_access_enabled = false

  # Zone-redundant HA requires an explicit primary zone and a different standby zone.
  zone = var.enable_ha ? coalesce(var.availability_zone, "1") : null

  dynamic "high_availability" {
    for_each = var.enable_ha ? [1] : []
    content {
      mode                      = "ZoneRedundant"
      standby_availability_zone = coalesce(var.standby_availability_zone, "2")
    }
  }

  lifecycle {
    ignore_changes = [zone]
  }

  tags = var.tags
}

resource "azurerm_postgresql_flexible_server_database" "app" {
  name      = "demandportal"
  server_id = azurerm_postgresql_flexible_server.this.id
  collation = "en_US.utf8"
  charset   = "utf8"
}

# Store the connection string directly in Key Vault (module.keyvault handles the secret creation
# by consuming these outputs) — see terraform/environments/<env>/main.tf wiring.
