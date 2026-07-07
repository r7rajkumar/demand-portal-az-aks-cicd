variable "environment" {
  type = string
}

variable "location" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "workload_identity_principal_id" {
  type = string
}

variable "pipeline_identity_principal_id" {
  type = string
}

variable "postgres_connection_string" {
  type      = string
  sensitive = true
}

variable "tags" {
  type    = map(string)
  default = {}
}
