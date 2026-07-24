locals {
  common_tags = {
    environment           = var.environment
    project               = var.project
    owner                 = var.owner
    "cost-center"         = var.cost_center
    "data-classification" = "internal"
    "managed-by"          = "terraform"
  }

  budget_notifications = merge(
    {
      for threshold in [50, 75, 90, 100] : "actual-${threshold}" => {
        threshold      = threshold
        threshold_type = "Actual"
      }
    },
    {
      for threshold in [75, 90, 100] : "forecast-${threshold}" => {
        threshold      = threshold
        threshold_type = "Forecasted"
      }
    },
  )
}

resource "azurerm_resource_group" "operations" {
  name     = "rg-alz-ops-${var.environment}-${var.location_short}"
  location = var.location
  tags     = local.common_tags
}

resource "azurerm_log_analytics_workspace" "operations" {
  name                = "law-alz-ops-${var.environment}-${var.location_short}"
  location            = azurerm_resource_group.operations.location
  resource_group_name = azurerm_resource_group.operations.name
  sku                 = "PerGB2018"
  retention_in_days   = var.workspace_retention_days

  # Azure diagnostics authenticate through the platform, not through workspace keys.
  allow_resource_only_permissions = false
  local_authentication_enabled    = false
  tags                            = local.common_tags
}

resource "azurerm_monitor_diagnostic_setting" "subscription_activity" {
  name                       = "diag-subscription-activity-to-law"
  target_resource_id         = "/subscriptions/${var.subscription_id}"
  log_analytics_workspace_id = azurerm_log_analytics_workspace.operations.id

  dynamic "enabled_log" {
    for_each = var.activity_log_categories

    content {
      category = enabled_log.value
    }
  }
}

resource "azurerm_log_analytics_workspace_table" "azure_activity" {
  workspace_id            = azurerm_log_analytics_workspace.operations.id
  name                    = "AzureActivity"
  plan                    = "Analytics"
  retention_in_days       = var.activity_log_retention_days
  total_retention_in_days = var.activity_log_retention_days

  depends_on = [azurerm_monitor_diagnostic_setting.subscription_activity]
}

resource "azurerm_consumption_budget_subscription" "landing_zone_development" {
  name            = "budget-alz-${var.environment}-${var.location_short}"
  subscription_id = "/subscriptions/${var.subscription_id}"
  amount          = var.budget_amount
  time_grain      = "Monthly"

  time_period {
    start_date = var.budget_start_date
  }

  # This budget follows every dev resource of this platform, not only the audit RG.
  filter {
    tag {
      name     = "project"
      operator = "In"
      values   = [var.project]
    }

    tag {
      name     = "environment"
      operator = "In"
      values   = [var.environment]
    }

    tag {
      name     = "cost-center"
      operator = "In"
      values   = [var.cost_center]
    }
  }

  dynamic "notification" {
    for_each = local.budget_notifications

    content {
      enabled        = true
      operator       = "GreaterThan"
      threshold      = notification.value.threshold
      threshold_type = notification.value.threshold_type
      contact_emails = var.budget_alert_emails
    }
  }
}
