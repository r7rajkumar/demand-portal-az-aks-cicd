variable "environment" {
  type    = string
  default = "prod"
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
  default = "Standard" # SLA-backed control plane for production
}

variable "node_vm_size" {
  type    = string
  default = "Standard_D4as_v4" # DASv4 family — avoid DASv5 zero-quota subs
}

variable "min_node_count" {
  type    = number
  default = 2
}

variable "max_node_count" {
  type    = number
  default = 6
}

variable "availability_zones" {
  type    = list(string)
  default = ["1", "2", "3"]
}

variable "postgres_sku" {
  type    = string
  default = "GP_Standard_D2s_v3"
}

variable "geo_redundant_backup_enabled" {
  type    = bool
  default = true
}

variable "enable_ha" {
  type    = bool
  default = true
}

variable "postgres_availability_zone" {
  type        = string
  default     = "1"
  description = "Primary zone for PostgreSQL flexible server (prod HA)."
}

variable "postgres_standby_availability_zone" {
  type        = string
  default     = "2"
  description = "Standby zone for zone-redundant PostgreSQL HA. Must differ from primary."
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
    environment = "prod"
    project     = "demandportal"
    managed_by  = "terraform"
  }
}
