terraform {
  required_version = ">= 1.9.0, < 2.0.0"

  # The bootstrap starts with a local state. After the Storage Account exists,
  # `terraform init -migrate-state` uses this empty configuration to move it to
  # the AzureRM backend described in backend.hcl.example.
  backend "azurerm" {}

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}
