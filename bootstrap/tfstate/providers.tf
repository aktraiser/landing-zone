provider "azurerm" {
  subscription_id = var.subscription_id

  # State data operations use Microsoft Entra ID, never a Storage Account key.
  storage_use_azuread             = true
  resource_provider_registrations = "none"

  features {}
}

data "azurerm_client_config" "current" {}
