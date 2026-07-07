resource "azurerm_container_registry" "this" {
  name                = "acrdemandportal${var.environment}"
  resource_group_name = var.resource_group_name
  location            = var.location
  sku                 = var.sku
  admin_enabled       = false # no admin credentials — RBAC/Workload Identity only

  # Retention policy for untagged manifests (industry-standard hygiene)
  dynamic "retention_policy" {
    for_each = var.sku == "Premium" ? [1] : []
    content {
      days    = 30
      enabled = true
    }
  }

  tags = var.tags
}

# Grant the pipeline identity AcrPush so it can push images without stored credentials
resource "azurerm_role_assignment" "pipeline_acr_push" {
  scope                = azurerm_container_registry.this.id
  role_definition_name = "AcrPush"
  principal_id         = var.pipeline_identity_principal_id
}
