variable "environment" {
  type = string
}

variable "location" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "aks_oidc_issuer_url" {
  type        = string
  description = "OIDC issuer URL of the AKS cluster (from module.aks.oidc_issuer_url). Known only after AKS is created."
}

variable "k8s_namespace" {
  type    = string
  default = "demandportal"
}

variable "k8s_service_account_name" {
  type    = string
  default = "demandportal-sa"
}

variable "azdo_oidc_issuer_url" {
  type        = string
  description = "https://vstoken.dev.azure.com/<AzureDevOps-Organization-ID>"
}

variable "azdo_service_connection_subject" {
  type        = string
  description = "sc://<org-name>/<project-name>/<service-connection-name>"
}

variable "tags" {
  type    = map(string)
  default = {}
}
