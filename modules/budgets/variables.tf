variable "name_prefix" {
  description = "Prefix applied to the SNS topic, budget, and IAM policy names created by this module."
  type        = string
  default     = "devsecops-baseline"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,30}[a-z0-9]$", var.name_prefix))
    error_message = "name_prefix must be 3-32 characters of lowercase letters, numbers, and hyphens, starting and ending with an alphanumeric character."
  }
}

variable "monthly_limit" {
  description = "Monthly cost limit for the budget, in units of currency."
  type        = number

  validation {
    condition     = var.monthly_limit > 0
    error_message = "monthly_limit must be greater than 0."
  }
}

variable "currency" {
  description = "Currency unit for the monthly budget limit."
  type        = string
  default     = "USD"

  validation {
    condition     = contains(["USD", "EUR", "CNY"], var.currency)
    error_message = "currency must be one of USD, EUR, or CNY."
  }
}

variable "warning_threshold" {
  description = "Percentage of monthly_limit at which the warning notification fires."
  type        = number
  default     = 80

  validation {
    condition     = var.warning_threshold > 0 && var.warning_threshold < 100
    error_message = "warning_threshold must be greater than 0 and less than 100."
  }
}

variable "alert_emails" {
  description = "Set of email addresses subscribed to the budget alert SNS topic. Each address must confirm its subscription from the SNS confirmation email before alerts are delivered."
  type        = set(string)

  validation {
    condition     = length(var.alert_emails) >= 1 && alltrue([for email in var.alert_emails : can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", email))])
    error_message = "alert_emails must contain at least one valid email address."
  }
}

variable "enable_actions" {
  description = "Opt-in toggle to enforce the budget: when actual spend reaches 100% of monthly_limit, AWS Budgets automatically attaches a module-created deny-all IAM policy to action_target_arn. The target loses all access until the policy is detached by another principal."
  type        = bool
  default     = false

  validation {
    condition     = contains([true, false], var.enable_actions)
    error_message = "enable_actions must be a boolean."
  }
}

variable "action_target_arn" {
  description = "ARN of the IAM role, user, or group that the budget action attaches the deny-all policy to. Required when enable_actions is true."
  type        = string
  default     = null

  validation {
    condition     = var.action_target_arn == null ? true : can(regex("^arn:aws[a-z-]*:iam::[0-9]{12}:(role|user|group)/[A-Za-z0-9+=,.@_-]+$", var.action_target_arn))
    error_message = "action_target_arn must be null or a valid IAM role, user, or group ARN."
  }
}

variable "action_execution_role_arn" {
  description = "ARN of an existing IAM role in this account, trusted by budgets.amazonaws.com, that AWS Budgets assumes to attach the deny-all policy. Required when enable_actions is true."
  type        = string
  default     = null

  validation {
    condition     = var.action_execution_role_arn == null ? true : can(regex("^arn:aws[a-z-]*:iam::[0-9]{12}:role/[A-Za-z0-9+=,.@_/-]+$", var.action_execution_role_arn))
    error_message = "action_execution_role_arn must be null or a valid IAM role ARN."
  }
}

variable "tags" {
  description = "Common tags applied to all taggable resources created by this module."
  type        = map(string)
  default     = {}

  validation {
    condition     = alltrue([for k, v in var.tags : length(k) >= 1 && length(k) <= 128 && length(v) <= 256])
    error_message = "Tag keys must be 1-128 characters and tag values must be at most 256 characters."
  }
}
