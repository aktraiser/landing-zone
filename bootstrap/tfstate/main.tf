locals {
  resource_group_name = "rg-alz-tfstate-${var.environment}-${var.location_short}"

  tags = {
    environment         = var.environment
    project             = var.project
    owner               = var.owner
    cost-center         = var.cost_center
    data-classification = "internal"
    managed-by          = "terraform"
  }
}

resource "azurerm_resource_group" "tfstate" {
  name     = local.resource_group_name
  location = var.location
  tags     = local.tags
}

resource "azurerm_storage_account" "tfstate" {
  name                     = var.storage_account_name
  resource_group_name      = azurerm_resource_group.tfstate.name
  location                 = azurerm_resource_group.tfstate.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"

  min_tls_version                   = "TLS1_2"
  allow_nested_items_to_be_public   = false
  shared_access_key_enabled         = false
  default_to_oauth_authentication   = true
  local_user_enabled                = false
  public_network_access_enabled     = true
  infrastructure_encryption_enabled = false

  network_rules {
    default_action = "Deny"
    bypass         = ["None"]
    ip_rules       = var.allowed_ip_addresses
  }

  blob_properties {
    versioning_enabled = true

    delete_retention_policy {
      days = var.recovery_retention_days
    }

    container_delete_retention_policy {
      days = var.recovery_retention_days
    }
  }

  tags = local.tags
}

# Owner or Contributor at the management-plane scope does not grant Blob data
# permissions. The bootstrap identity receives only the data role it needs.
resource "azurerm_role_assignment" "bootstrap_blob_contributor" {
  scope                = azurerm_storage_account.tfstate.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "azurerm_storage_container" "state" {
  name                  = "tfstate"
  storage_account_id    = azurerm_storage_account.tfstate.id
  container_access_type = "private"

  depends_on = [azurerm_role_assignment.bootstrap_blob_contributor]
}

# State must not disappear with an accidental resource deletion. The lock must
# be deliberately removed in a documented decommissioning procedure.
resource "azurerm_management_lock" "tfstate_cannot_delete" {
  name       = "lock-tfstate-cannot-delete"
  scope      = azurerm_storage_account.tfstate.id
  lock_level = "CanNotDelete"
  notes      = "Terraform remote state: remove only through an approved decommissioning procedure."

  depends_on = [azurerm_storage_container.state]
}
