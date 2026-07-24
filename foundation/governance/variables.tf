variable "subscription_id" {
  description = "Azure subscription hosting the development Landing Zone."
  type        = string
}

variable "location" {
  description = "Azure region for governance and audit resources."
  type        = string
  default     = "francecentral"
}

variable "location_short" {
  description = "Short Azure region code used in names."
  type        = string
  default     = "frc"
}

variable "environment" {
  description = "Landing Zone environment."
  type        = string
  default     = "dev"
}

variable "project" {
  description = "Project tag applied to all Landing Zone resources."
  type        = string
  default     = "landing-zone"
}

variable "owner" {
  description = "Operational owner tag."
  type        = string
  default     = "soft-it-platform"
}

variable "cost_center" {
  description = "Approved financial cost center. It must not be a placeholder."
  type        = string

  validation {
    condition     = length(trimspace(var.cost_center)) > 0 && lower(trimspace(var.cost_center)) != "to-be-confirmed"
    error_message = "cost_center must be an approved non-empty value before apply."
  }
}

variable "budget_amount" {
  description = "Monthly Landing Zone development budget in the billing currency."
  type        = number
  default     = 150

  validation {
    condition     = var.budget_amount > 0
    error_message = "budget_amount must be greater than zero."
  }
}

variable "budget_start_date" {
  description = "First day of a current or future month, in RFC3339 UTC format, used to start the budget."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{4}-[0-9]{2}-01T00:00:00Z$", var.budget_start_date))
    error_message = "budget_start_date must use YYYY-MM-01T00:00:00Z."
  }
}

variable "budget_alert_emails" {
  description = "Approved recipients for budget alerts. Keep this local, never in committed Terraform variables."
  type        = set(string)

  validation {
    condition     = length(var.budget_alert_emails) > 0 && alltrue([for email in var.budget_alert_emails : can(regex("^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$", email))])
    error_message = "budget_alert_emails must contain at least one valid email address."
  }
}

variable "workspace_retention_days" {
  description = "Default interactive retention for operational Log Analytics tables."
  type        = number
  default     = 30

  validation {
    condition     = var.workspace_retention_days >= 30 && var.workspace_retention_days <= 730
    error_message = "workspace_retention_days must be between 30 and 730."
  }
}

variable "activity_log_retention_days" {
  description = "Interactive retention for the AzureActivity Log Analytics table."
  type        = number
  default     = 90

  validation {
    condition     = var.activity_log_retention_days >= 30 && var.activity_log_retention_days <= 730
    error_message = "activity_log_retention_days must be between 30 and 730."
  }
}

variable "activity_log_categories" {
  description = "Subscription Activity Log categories sent to Log Analytics."
  type        = set(string)
  default = [
    "Administrative",
    "Security",
    "ServiceHealth",
    "Alert",
    "Recommendation",
    "Policy",
    "Autoscale",
    "ResourceHealth",
  ]
}
