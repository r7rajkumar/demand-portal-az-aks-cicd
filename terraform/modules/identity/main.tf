# User-assigned managed identity for the application workload (pod -> Key Vault, etc.)
resource "azurerm_user_assigned_identity" "workload" {
  name                = "mi-demandportal-workload-${var.environment}"
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = var.tags
}

# Federated credential: trusts JWTs issued by the AKS OIDC issuer for a specific
# namespace + ServiceAccount. No client secret is ever created or stored.
resource "azurerm_federated_identity_credential" "workload" {
  name                = "fic-demandportal-workload-${var.environment}"
  resource_group_name = var.resource_group_name
  parent_id           = azurerm_user_assigned_identity.workload.id
  audience            = ["api://AzureADTokenExchange"]
  issuer              = var.aks_oidc_issuer_url
  subject             = "system:serviceaccount:${var.k8s_namespace}:${var.k8s_service_account_name}"
}

# User-assigned managed identity for the Azure DevOps pipeline (build/push/deploy)
resource "azurerm_user_assigned_identity" "pipeline" {
  name                = "mi-demandportal-pipeline-${var.environment}"
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = var.tags
}

# Federated credential trusting Azure DevOps' OIDC issuer for a specific
# service connection subject. This is what lets the pipeline authenticate
# with zero stored secrets.
resource "azurerm_federated_identity_credential" "pipeline" {
  name                = "fic-demandportal-pipeline-${var.environment}"
  resource_group_name = var.resource_group_name
  parent_id           = azurerm_user_assigned_identity.pipeline.id
  audience            = ["api://AzureADTokenExchange"]
  issuer              = var.azdo_oidc_issuer_url
  subject             = var.azdo_service_connection_subject
}
