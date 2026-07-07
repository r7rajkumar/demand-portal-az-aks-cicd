variable "environment" {
  type = string
}

variable "location" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "sku" {
  type    = string
  default = "Standard"
}

variable "pipeline_identity_principal_id" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}
