variable "location" {
  type        = string
  description = "Azure region for bootstrap resources."
  default     = "australiaeast"
}

variable "environment" {
  type        = string
  description = "Target environment label (dev, sit, prod). Used for tagging and bootstrap identity naming."
  validation {
    condition     = contains(["dev", "sit", "prod"], var.environment)
    error_message = "environment must be one of: dev, sit, prod."
  }
}

variable "create_shared_infrastructure" {
  type        = bool
  description = "Create the shared tfstate resource group, storage account, and container. Set false for sit/prod when dev bootstrap already created them in the same subscription."
  default     = true
}

variable "resource_group_name" {
  type        = string
  description = "Resource group that hosts the Terraform remote state storage account."
  default     = "rg-demandportal-tfstate"
}

variable "storage_account_name" {
  type        = string
  description = "Globally unique storage account name for Terraform state. Must match backend.tf in environments/<env>."
  default     = "sademandportaltfstate"
}

variable "container_name" {
  type        = string
  description = "Blob container that holds per-environment state files."
  default     = "tfstate"
}

variable "state_blob_key" {
  type        = string
  description = "Expected blob key used by environments/<env>/backend.tf (informational output only)."
  default     = null
}

variable "create_pipeline_bootstrap_identity" {
  type        = bool
  description = "Create a user-assigned managed identity for the first Azure DevOps pipeline run (before main infra Terraform creates the long-lived pipeline identity)."
  default     = true
}

variable "azdo_oidc_issuer_url" {
  type        = string
  description = "Azure DevOps OIDC issuer, e.g. https://vstoken.dev.azure.com/<org-guid>. Required when create_pipeline_bootstrap_identity is true."
  default     = ""
}

variable "azdo_service_connection_subject" {
  type        = string
  description = "Federated credential subject for the workload-identity service connection, e.g. sc://<org>/DemandPortal/sc-demandportal-dev-workload-identity."
  default     = ""
}

variable "grant_subscription_contributor" {
  type        = bool
  description = "Grant the bootstrap pipeline identity Contributor on the subscription so the first infra Terraform apply can create resources."
  default     = true
}

variable "tags" {
  type = map(string)
  default = {
    project    = "demandportal"
    managed_by = "terraform-bootstrap"
  }
}
