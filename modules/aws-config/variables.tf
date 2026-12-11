variable "name_prefix" {
  description = "Prefix applied to AWS Config resource names (bucket, IAM role, KMS alias)."
  type        = string
  default     = "devsecops-baseline"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,30}[a-z0-9]$", var.name_prefix))
    error_message = "name_prefix must be 3-32 characters of lowercase letters, numbers, and hyphens, starting and ending with an alphanumeric character."
  }
}

variable "bucket_name" {
  description = "Optional explicit S3 bucket name for AWS Config delivery. If null, a globally unique name is constructed using name_prefix, account ID, and region."
  type        = string
  default     = null

  validation {
    condition     = var.bucket_name == null ? true : can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", var.bucket_name))
    error_message = "bucket_name must be null or a valid 3-63 character S3 bucket name."
  }
}

variable "bucket_force_destroy" {
  description = "Whether Terraform may delete the AWS Config S3 bucket even when it contains objects. Keep false in production."
  type        = bool
  default     = false

  validation {
    condition     = contains([true, false], var.bucket_force_destroy)
    error_message = "bucket_force_destroy must be a boolean."
  }
}

variable "s3_key_prefix" {
  description = "Optional S3 key prefix for AWS Config delivery files."
  type        = string
  default     = null

  validation {
    condition     = var.s3_key_prefix == null ? true : can(regex("^[A-Za-z0-9/_-]{1,128}$", var.s3_key_prefix))
    error_message = "s3_key_prefix must be null or 1-128 alphanumeric, slash, underscore, or hyphen characters."
  }
}

variable "log_retention_days" {
  description = "Number of days to retain AWS Config delivery objects and noncurrent versions in S3 before expiration."
  type        = number
  default     = 365

  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 3650 && floor(var.log_retention_days) == var.log_retention_days
    error_message = "log_retention_days must be a whole number between 30 and 3650."
  }
}

variable "kms_key_arn" {
  description = "Optional existing KMS key ARN for encrypting AWS Config S3 objects and deliveries. When null, the module creates a dedicated customer-managed KMS key with rotation enabled."
  type        = string
  default     = null

  validation {
    condition     = var.kms_key_arn == null ? true : can(regex("^arn:aws[a-z-]*:kms:[a-z0-9-]+:[0-9]{12}:key/[A-Za-z0-9-]+$", var.kms_key_arn))
    error_message = "kms_key_arn must be null or a valid AWS KMS key ARN."
  }
}

variable "kms_deletion_window_in_days" {
  description = "Waiting period in days before a module-managed KMS key is deleted after destruction."
  type        = number
  default     = 30

  validation {
    condition     = var.kms_deletion_window_in_days >= 7 && var.kms_deletion_window_in_days <= 30 && floor(var.kms_deletion_window_in_days) == var.kms_deletion_window_in_days
    error_message = "kms_deletion_window_in_days must be a whole number between 7 and 30."
  }
}

variable "recorder_name" {
  description = "Name of the AWS Config configuration recorder."
  type        = string
  default     = "default"

  validation {
    condition     = can(regex("^[A-Za-z0-9_-]{1,256}$", var.recorder_name))
    error_message = "recorder_name must be 1-256 characters of letters, numbers, underscores, or hyphens."
  }
}

variable "delivery_channel_name" {
  description = "Name of the AWS Config delivery channel."
  type        = string
  default     = "default"

  validation {
    condition     = can(regex("^[A-Za-z0-9_-]{1,256}$", var.delivery_channel_name))
    error_message = "delivery_channel_name must be 1-256 characters of letters, numbers, underscores, or hyphens."
  }
}

variable "include_global_resource_types" {
  description = "Whether AWS Config records global IAM resources in this region. Enable in only one primary region per account."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.include_global_resource_types)
    error_message = "include_global_resource_types must be a boolean."
  }
}

variable "recording_frequency" {
  description = "Recording frequency for AWS Config configuration changes (CONTINUOUS or DAILY)."
  type        = string
  default     = "CONTINUOUS"

  validation {
    condition     = contains(["CONTINUOUS", "DAILY"], var.recording_frequency)
    error_message = "recording_frequency must be either CONTINUOUS or DAILY."
  }
}

variable "delivery_frequency" {
  description = "Frequency with which AWS Config delivers configuration snapshots to S3."
  type        = string
  default     = "TwentyFour_Hours"

  validation {
    condition = contains([
      "One_Hour",
      "Three_Hours",
      "Six_Hours",
      "Twelve_Hours",
      "TwentyFour_Hours",
    ], var.delivery_frequency)
    error_message = "delivery_frequency must be one of One_Hour, Three_Hours, Six_Hours, Twelve_Hours, or TwentyFour_Hours."
  }
}

variable "is_recording_enabled" {
  description = "Whether the AWS Config configuration recorder is actively recording."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.is_recording_enabled)
    error_message = "is_recording_enabled must be a boolean."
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
