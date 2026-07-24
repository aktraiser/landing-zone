output "operations_resource_group_name" {
  description = "Resource Group hosting the operational audit destination."
  value       = azurerm_resource_group.operations.name
}

output "log_analytics_workspace_id" {
  description = "Log Analytics Workspace receiving the subscription Activity Logs."
  value       = azurerm_log_analytics_workspace.operations.id
}

output "budget_name" {
  description = "Subscription budget filtering all tagged development Landing Zone resources."
  value       = azurerm_consumption_budget_subscription.landing_zone_development.name
}
