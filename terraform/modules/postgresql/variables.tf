variable "environment" {
  type = string
}

variable "location" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "postgres_subnet_id" {
  type = string
}

variable "private_dns_zone_id" {
  type = string
}

variable "sku_name" {
  type    = string
  default = "B_Standard_B1ms"
}

variable "storage_mb" {
  type    = number
  default = 32768
}

variable "postgres_version" {
  type    = string
  default = "16"
}

variable "backup_retention_days" {
  type    = number
  default = 7
}

variable "geo_redundant_backup_enabled" {
  type    = bool
  default = false
}

variable "enable_ha" {
  type    = bool
  default = false
}

variable "availability_zone" {
  type        = string
  default     = null
  description = "Primary availability zone. Set with standby_availability_zone when enable_ha is true."
}

variable "standby_availability_zone" {
  type        = string
  default     = null
  description = "Standby zone for zone-redundant HA. Must differ from availability_zone."
}

variable "tags" {
  type    = map(string)
  default = {}
}
