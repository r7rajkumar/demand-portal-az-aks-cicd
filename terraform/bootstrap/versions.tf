terraform {
  required_version = ">= 1.7.0"

  # Bootstrap uses local state on purpose — it provisions the remote backend that
  # environment Terraform configs depend on. Do not point this config at azurerm
  # backend or you create a chicken-and-egg dependency.
  backend "local" {
    path = "terraform.tfstate"
  }

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.90"
    }
  }
}

provider "azurerm" {
  features {}
}
