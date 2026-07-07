variable "environment" {
  type        = string
  description = "Environment name: dev, sit, prod"
}

variable "location" {
  type    = string
  default = "australiaeast"
}

variable "vnet_address_space" {
  type = string
}

variable "aks_subnet_prefix" {
  type = string
}

variable "postgres_subnet_prefix" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}
