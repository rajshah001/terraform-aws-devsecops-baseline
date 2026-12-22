variable "aws_region" {
  description = "AWS region for the example budgets deployment."
  type        = string
  default     = "us-east-1"

  validation {
    condition     = can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]$", var.aws_region))
    error_message = "aws_region must be a valid AWS region identifier."
  }
}

variable "name_prefix" {
  description = "Resource name prefix for the example budget, SNS topic, and IAM policy."
  type        = string
  default     = "acme-prod"
}

variable "monthly_limit" {
  description = "Monthly cost limit for the example budget."
  type        = number
  default     = 100
}

variable "currency" {
  description = "Currency unit for the example monthly budget limit."
  type        = string
  default     = "USD"
}

variable "warning_threshold" {
  description = "Percentage of the monthly limit at which the warning notification fires."
  type        = number
  default     = 80
}

variable "alert_emails" {
  description = "Email addresses subscribed to the example budget alert SNS topic."
  type        = set(string)
  default     = ["finops@example.com"]
}

variable "enable_actions" {
  description = "Opt-in toggle to attach a deny-all IAM policy to action_target_arn at 100% of the example budget."
  type        = bool
  default     = false
}

variable "action_target_arn" {
  description = "ARN of the IAM role, user, or group that the example budget action denies. Required when enable_actions is true."
  type        = string
  default     = null
}

variable "action_execution_role_arn" {
  description = "ARN of the existing IAM role that AWS Budgets assumes to run the example budget action. Required when enable_actions is true."
  type        = string
  default     = null
}

variable "tags" {
  description = "Common tags applied to the example budget resources."
  type        = map(string)
  default = {
    Environment = "production"
    ManagedBy   = "opentofu"
    Baseline    = "devsecops"
  }
}
