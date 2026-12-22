variable "name_prefix" {
  description = "Prefix applied to the KMS key alias and Name tag (alias/<name_prefix>-<alias_suffix>)."
  type        = string
  default     = "devsecops-baseline"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,30}[a-z0-9]$", var.name_prefix))
    error_message = "name_prefix must be 3-32 characters of lowercase letters, numbers, and hyphens, starting and ending with an alphanumeric character."
  }
}

variable "alias_suffix" {
  description = "Suffix appended to '<name_prefix>-' to form the KMS alias name and key Name tag."
  type        = string
  default     = "workloads"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{0,61}[a-z0-9]$", var.alias_suffix))
    error_message = "alias_suffix must be 2-63 characters of lowercase letters, numbers, and hyphens, starting and ending with an alphanumeric character."
  }
}

variable "key_administrator_arns" {
  description = "Set of IAM role or user ARNs allowed to administer the KMS key (create grants, change rotation and key state, update, tag, describe, and list). Wildcards and account-root ARNs are rejected. When empty, no administrator statement is added to the key policy."
  type        = set(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.key_administrator_arns : can(regex("^arn:aws[a-z-]*:iam::[0-9]{12}:(role|user)/[A-Za-z0-9+=,.@_/-]+$", arn))])
    error_message = "Every entry in key_administrator_arns must be a valid IAM role or user ARN without wildcards."
  }
}

variable "key_user_arns" {
  description = "Set of IAM role or user ARNs allowed to use the KMS key for cryptographic operations (decrypt, encrypt, re-encrypt, generate data keys, describe). Wildcards and account-root ARNs are rejected. When empty, no user statement is added to the key policy."
  type        = set(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.key_user_arns : can(regex("^arn:aws[a-z-]*:iam::[0-9]{12}:(role|user)/[A-Za-z0-9+=,.@_/-]+$", arn))])
    error_message = "Every entry in key_user_arns must be a valid IAM role or user ARN without wildcards."
  }
}

variable "allowed_via_services" {
  description = "Optional set of AWS service endpoints (for example, 's3.us-east-1.amazonaws.com') through which key_user_arns may use the key. When set, the key_user_arns statement applies only to requests made through these services (kms:ViaService)."
  type        = set(string)
  default     = []

  validation {
    condition     = alltrue([for service in var.allowed_via_services : can(regex("^[a-z0-9-]+(\\.[a-z0-9-]+)+$", service))])
    error_message = "Every entry in allowed_via_services must be a lowercase AWS service endpoint such as s3.us-east-1.amazonaws.com, without wildcards."
  }
}

variable "rotation_period_in_days" {
  description = "Rotation period in days for automatic key rotation, which is always enabled (90-2560)."
  type        = number
  default     = 365

  validation {
    condition     = var.rotation_period_in_days >= 90 && var.rotation_period_in_days <= 2560 && floor(var.rotation_period_in_days) == var.rotation_period_in_days
    error_message = "rotation_period_in_days must be a whole number between 90 and 2560 days."
  }
}

variable "deletion_window_in_days" {
  description = "Waiting period in days before the KMS key is deleted after destruction."
  type        = number
  default     = 30

  validation {
    condition     = var.deletion_window_in_days >= 7 && var.deletion_window_in_days <= 30 && floor(var.deletion_window_in_days) == var.deletion_window_in_days
    error_message = "deletion_window_in_days must be a whole number between 7 and 30."
  }
}

variable "is_enabled" {
  description = "Whether the KMS key is enabled. Set to false to temporarily disable the key without deleting it."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.is_enabled)
    error_message = "is_enabled must be a boolean."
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
