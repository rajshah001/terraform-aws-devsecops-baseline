variable "minimum_password_length" {
  description = "Minimum number of characters allowed in IAM user passwords. CIS AWS Foundations Benchmark recommends at least 14."
  type        = number
  default     = 14

  validation {
    condition     = var.minimum_password_length >= 8 && var.minimum_password_length <= 128 && floor(var.minimum_password_length) == var.minimum_password_length
    error_message = "minimum_password_length must be a whole number between 8 and 128 (AWS limits)."
  }
}

variable "require_symbols" {
  description = "Whether IAM user passwords must contain at least one symbol."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.require_symbols)
    error_message = "require_symbols must be a boolean."
  }
}

variable "require_numbers" {
  description = "Whether IAM user passwords must contain at least one number."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.require_numbers)
    error_message = "require_numbers must be a boolean."
  }
}

variable "require_uppercase_characters" {
  description = "Whether IAM user passwords must contain at least one uppercase character."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.require_uppercase_characters)
    error_message = "require_uppercase_characters must be a boolean."
  }
}

variable "require_lowercase_characters" {
  description = "Whether IAM user passwords must contain at least one lowercase character."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.require_lowercase_characters)
    error_message = "require_lowercase_characters must be a boolean."
  }
}

variable "allow_users_to_change_password" {
  description = "Whether IAM users may change their own password. Required for password rotation to work without administrator involvement."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.allow_users_to_change_password)
    error_message = "allow_users_to_change_password must be a boolean."
  }
}

variable "expire_passwords" {
  description = "Whether IAM user passwords expire. When false, max_password_age is ignored and planned as 0, which disables expiration."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.expire_passwords)
    error_message = "expire_passwords must be a boolean."
  }
}

variable "hard_expiry" {
  description = "Whether IAM users are blocked from changing their own password after it expires. Defaults to false so users can self-reset expired passwords."
  type        = bool
  default     = false

  validation {
    condition     = contains([true, false], var.hard_expiry)
    error_message = "hard_expiry must be a boolean."
  }
}

variable "max_password_age" {
  description = "Number of days before IAM user passwords expire. Used only when expire_passwords is true; CIS AWS Foundations Benchmark allows at most 90. AWS rejects values above 1095."
  type        = number
  default     = 90

  validation {
    condition = var.expire_passwords ? (
      var.max_password_age >= 1 && var.max_password_age <= 90 && floor(var.max_password_age) == var.max_password_age
      ) : (
      var.max_password_age >= 0 && var.max_password_age <= 1095 && floor(var.max_password_age) == var.max_password_age
    )
    error_message = "max_password_age must be a whole number between 1 and 90 when expire_passwords is true, or between 0 and 1095 (AWS limit) when expire_passwords is false."
  }
}

variable "password_reuse_prevention" {
  description = "Number of previous passwords IAM users are prevented from reusing. CIS AWS Foundations Benchmark recommends 24 (AWS maximum)."
  type        = number
  default     = 24

  validation {
    condition     = var.password_reuse_prevention >= 1 && var.password_reuse_prevention <= 24 && floor(var.password_reuse_prevention) == var.password_reuse_prevention
    error_message = "password_reuse_prevention must be a whole number between 1 and 24 (AWS limits)."
  }
}
