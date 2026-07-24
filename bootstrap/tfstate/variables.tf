variable "subscription_id" {
  description = "Azure subscription hosting the development Landing Zone."
  type        = string
}

variable "location" {
  description = "Azure region for bootstrap resources."
  type        = string
  default     = "francecentral"
}

variable "location_short" {
  description = "Short region code used in names."
  type        = string
  default     = "frc"
}

variable "environment" {
  description = "Landing Zone environment."
  type        = string
  default     = "dev"
}

variable "project" {
  description = "Project tag applied to all bootstrap resources."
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

variable "storage_account_name" {
  description = "Globally unique, lowercase Storage Account name for Terraform state."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]{3,24}$", var.storage_account_name))
    error_message = "storage_account_name must contain 3 to 24 lowercase letters or digits."
  }
}

variable "allowed_ip_addresses" {
  description = "Public IPv4 addresses allowed during the one-time local bootstrap."
  type        = set(string)

  validation {
    condition     = length(var.allowed_ip_addresses) > 0
    error_message = "At least one approved bootstrap IPv4 address is required."
  }
}

variable "recovery_retention_days" {
  description = "Number of days for Blob and container soft delete."
  type        = number
  default     = 30

  validation {
    condition     = var.recovery_retention_days >= 7 && var.recovery_retention_days <= 365
    error_message = "recovery_retention_days must be between 7 and 365."
  }
}
