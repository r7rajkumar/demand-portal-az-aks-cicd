variable "environment" {
  type    = string
  default = "dev"
}

variable "location" {
  type    = string
  default = "australiaeast"
}

variable "kubernetes_version" {
  type    = string
  default = "1.35"
}

variable "aks_sku_tier" {
  type    = string
  default = "Free"
}

variable "node_vm_size" {
  type    = string
  default = "Standard_D2as_v4" # DASv4 family — DASv5 has 0 vCPU quota on many subs
}

variable "min_node_count" {
  type    = number
  default = 1
}

variable "max_node_count" {
  type    = number
  default = 2
}

variable "availability_zones" {
  type    = list(string)
  default = []
}

variable "postgres_sku" {
  type    = string
  default = "B_Standard_B1ms"
}

variable "geo_redundant_backup_enabled" {
  type    = bool
  default = false
}

variable "enable_ha" {
  type    = bool
  default = false
}

variable "azdo_oidc_issuer_url" {
  type        = string
  description = "https://vstoken.dev.azure.com/<AzureDevOps-Organization-ID>"
}

variable "azdo_service_connection_subject" {
  type        = string
  description = "sc://<org-name>/<project-name>/<service-connection-name>"
}

variable "bootstrap_pipeline_principal_id" {
  type        = string
  description = "Optional principal ID of mi-demandportal-pipeline-bootstrap-<env> while the ADO service connection still uses the bootstrap identity."
  default     = ""
}

variable "tags" {
  type = map(string)
  default = {
    environment = "dev"
    project     = "demandportal"
    managed_by  = "terraform"
  }
}
