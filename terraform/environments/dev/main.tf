module "networking" {
  source = "../../modules/networking"

  environment             = var.environment
  location                = var.location
  vnet_address_space      = "10.10.0.0/16"
  aks_subnet_prefix       = "10.10.1.0/24"
  postgres_subnet_prefix  = "10.10.2.0/24"
  tags                    = var.tags
}

# --- Identity bootstrap: AKS must exist before we know its OIDC issuer URL,
# but the AKS module needs the ACR ID and the pipeline identity needs to exist
# for RBAC grants. Terraform resolves this fine via implicit dependency graph
# as long as we reference module outputs, not hardcoded values.

module "acr_bootstrap_identity" {
  source = "../../modules/identity"

  environment                      = var.environment
  location                         = var.location
  resource_group_name              = module.networking.resource_group_name
  aks_oidc_issuer_url              = module.aks.oidc_issuer_url
  k8s_namespace                    = "demandportal"
  k8s_service_account_name         = "demandportal-sa"
  azdo_oidc_issuer_url             = var.azdo_oidc_issuer_url
  azdo_service_connection_subject  = var.azdo_service_connection_subject
  tags                             = var.tags
}

module "acr" {
  source = "../../modules/acr"

  environment                     = var.environment
  location                        = var.location
  resource_group_name             = module.networking.resource_group_name
  sku                              = "Standard"
  pipeline_identity_principal_id   = module.acr_bootstrap_identity.pipeline_identity_principal_id
  tags                             = var.tags
}

module "aks" {
  source = "../../modules/aks"

  environment          = var.environment
  location             = var.location
  resource_group_name  = module.networking.resource_group_name
  aks_subnet_id        = module.networking.aks_subnet_id
  acr_id               = module.acr.acr_id
  kubernetes_version   = var.kubernetes_version
  sku_tier             = var.aks_sku_tier
  node_vm_size         = var.node_vm_size
  min_node_count       = var.min_node_count
  max_node_count       = var.max_node_count
  availability_zones   = var.availability_zones
  tags                 = var.tags
}

# Grant pipeline (and optional bootstrap) identities kubectl/Helm access on AKS.
# Must live here — not in the AKS module — to avoid a cycle with the identity module.
locals {
  pipeline_aks_principal_ids = compact([
    module.acr_bootstrap_identity.pipeline_identity_principal_id,
    var.bootstrap_pipeline_principal_id,
  ])
}

resource "azurerm_role_assignment" "pipeline_aks_cluster_user" {
  for_each = toset(local.pipeline_aks_principal_ids)

  scope                = module.aks.cluster_id
  role_definition_name = "Azure Kubernetes Service Cluster User Role"
  principal_id         = each.value
}

resource "azurerm_role_assignment" "pipeline_aks_rbac_admin" {
  for_each = toset(local.pipeline_aks_principal_ids)

  scope                = module.aks.cluster_id
  role_definition_name = "Azure Kubernetes Service RBAC Cluster Admin"
  principal_id         = each.value
}

module "postgresql" {
  source = "../../modules/postgresql"

  environment                  = var.environment
  location                     = var.location
  resource_group_name           = module.networking.resource_group_name
  postgres_subnet_id            = module.networking.postgres_subnet_id
  private_dns_zone_id           = module.networking.postgres_private_dns_zone_id
  sku_name                      = var.postgres_sku
  backup_retention_days         = 7
  geo_redundant_backup_enabled  = var.geo_redundant_backup_enabled
  enable_ha                     = var.enable_ha
  tags                          = var.tags
}

module "keyvault" {
  source = "../../modules/keyvault"

  environment                      = var.environment
  location                         = var.location
  resource_group_name               = module.networking.resource_group_name
  workload_identity_principal_id    = module.acr_bootstrap_identity.workload_identity_principal_id
  pipeline_identity_principal_id    = module.acr_bootstrap_identity.pipeline_identity_principal_id
  postgres_connection_string        = module.postgresql.connection_string
  tags                              = var.tags
}
