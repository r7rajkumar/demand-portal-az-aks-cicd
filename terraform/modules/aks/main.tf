resource "azurerm_kubernetes_cluster" "this" {
  name                = "aks-demandportal-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  dns_prefix          = "demandportal-${var.environment}"
  kubernetes_version  = var.kubernetes_version
  sku_tier            = var.sku_tier # "Free" for dev/sit, "Standard" for prod

  oidc_issuer_enabled       = true
  workload_identity_enabled = true

  default_node_pool {
    name                = "agentpool"
    vm_size             = var.node_vm_size
    vnet_subnet_id      = var.aks_subnet_id
    enable_auto_scaling = true
    min_count           = var.min_node_count
    max_count           = var.max_node_count
    os_sku              = "Ubuntu"
    zones               = var.availability_zones
  }

  identity {
    type = "SystemAssigned"
  }

  network_profile {
    network_plugin      = "azure"
    network_plugin_mode = "overlay"
    network_policy      = "calico"
    load_balancer_sku   = "standard"
  }

  key_vault_secrets_provider {
    secret_rotation_enabled  = true
    secret_rotation_interval = "2m"
  }

  web_app_routing { dns_zone_ids = [] }

  # managed = true enables AKS-managed Entra ID (required). Deprecated in provider
  # v4 but mandatory on azurerm 3.x — ignore the validate warning.
  azure_active_directory_role_based_access_control {
    managed            = true
    azure_rbac_enabled = true
  }

  tags = var.tags

  lifecycle {
    ignore_changes = [
      default_node_pool[0].node_count, # allow autoscaler to manage this post-deploy
    ]
  }
}

# Grant the cluster's kubelet identity AcrPull on the shared ACR
resource "azurerm_role_assignment" "aks_acr_pull" {
  scope                = var.acr_id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_kubernetes_cluster.this.kubelet_identity[0].object_id
}
