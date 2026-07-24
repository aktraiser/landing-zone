output "resource_group_name" {
  description = "Resource Group containing the Terraform state backend."
  value       = azurerm_resource_group.tfstate.name
}

output "storage_account_name" {
  description = "Storage Account name to use in backend configuration."
  value       = azurerm_storage_account.tfstate.name
}

output "container_name" {
  description = "Private container storing Terraform states."
  value       = azurerm_storage_container.state.name
}
