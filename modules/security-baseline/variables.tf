variable "name_prefix" {
  description = "Prefix applied to security baseline resource names (KMS alias, IAM role, flow log names)."
  type        = string
  default     = "devsecops-baseline"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,30}[a-z0-9]$", var.name_prefix))
    error_message = "name_prefix must be 3-32 characters of lowercase letters, numbers, and hyphens, starting and ending with an alphanumeric character."
  }
}

variable "enable_s3_account_public_access_block" {
  description = "Enable account-level S3 Block Public Access. Set to true in only one primary region/stack per AWS account."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.enable_s3_account_public_access_block)
    error_message = "enable_s3_account_public_access_block must be a boolean."
  }
}

variable "enable_ebs_encryption_by_default" {
  description = "Enable EBS encryption by default in the current AWS region."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.enable_ebs_encryption_by_default)
    error_message = "enable_ebs_encryption_by_default must be a boolean."
  }
}

variable "ebs_default_kms_key_arn" {
  description = "Optional customer-managed KMS key ARN to set as the regional default EBS encryption key. When null, AWS uses the default aws/ebs key."
  type        = string
  default     = null

  validation {
    condition     = var.ebs_default_kms_key_arn == null ? true : can(regex("^arn:aws[a-z-]*:kms:[a-z0-9-]+:[0-9]{12}:key/[A-Za-z0-9-]+$", var.ebs_default_kms_key_arn))
    error_message = "ebs_default_kms_key_arn must be null or a valid AWS KMS key ARN."
  }
}

variable "enable_vpc_flow_logs" {
  description = "Enable VPC Flow Logs to a KMS-encrypted CloudWatch Log Group for every VPC in vpc_ids."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.enable_vpc_flow_logs)
    error_message = "enable_vpc_flow_logs must be a boolean."
  }
}

variable "vpc_ids" {
  description = "Set of VPC IDs in the current region for which VPC Flow Logs will be enabled."
  type        = set(string)
  default     = []

  validation {
    condition     = alltrue([for id in var.vpc_ids : can(regex("^vpc-[0-9a-f]{8}([0-9a-f]{9})?$", id))])
    error_message = "Every entry in vpc_ids must be a valid AWS VPC ID (for example, vpc-0123456789abcdef0)."
  }
}

variable "flow_log_group_name" {
  description = "Name of the CloudWatch Log Group receiving VPC Flow Logs."
  type        = string
  default     = "/aws/vpc/flow-logs"

  validation {
    condition     = can(regex("^[A-Za-z0-9._/#-]{1,512}$", var.flow_log_group_name))
    error_message = "flow_log_group_name must be 1-512 valid CloudWatch Log Group name characters."
  }
}

variable "flow_log_retention_days" {
  description = "Retention period in days for VPC Flow Logs stored in CloudWatch Logs."
  type        = number
  default     = 365

  validation {
    condition = contains([
      1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180,
      365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653,
    ], var.flow_log_retention_days)
    error_message = "flow_log_retention_days must be a valid AWS CloudWatch Logs retention value."
  }
}

variable "flow_log_traffic_type" {
  description = "Type of VPC traffic to capture in flow logs (ACCEPT, REJECT, or ALL)."
  type        = string
  default     = "ALL"

  validation {
    condition     = contains(["ACCEPT", "REJECT", "ALL"], var.flow_log_traffic_type)
    error_message = "flow_log_traffic_type must be one of ACCEPT, REJECT, or ALL."
  }
}

variable "flow_log_max_aggregation_interval" {
  description = "Maximum interval of time in seconds during which a flow of packets is captured and aggregated into a flow log record (60 or 600)."
  type        = number
  default     = 600

  validation {
    condition     = contains([60, 600], var.flow_log_max_aggregation_interval)
    error_message = "flow_log_max_aggregation_interval must be either 60 or 600."
  }
}

variable "flow_logs_kms_key_arn" {
  description = "Optional existing KMS key ARN for encrypting the VPC Flow Logs CloudWatch Log Group. When null, the module creates a dedicated customer-managed KMS key with rotation enabled."
  type        = string
  default     = null

  validation {
    condition     = var.flow_logs_kms_key_arn == null ? true : can(regex("^arn:aws[a-z-]*:kms:[a-z0-9-]+:[0-9]{12}:key/[A-Za-z0-9-]+$", var.flow_logs_kms_key_arn))
    error_message = "flow_logs_kms_key_arn must be null or a valid AWS KMS key ARN."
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

variable "enable_guardduty" {
  description = "Opt-in toggle to enable an AWS GuardDuty detector in the current region. Disabled by default because GuardDuty incurs ongoing AWS charges."
  type        = bool
  default     = false

  validation {
    condition     = contains([true, false], var.enable_guardduty)
    error_message = "enable_guardduty must be a boolean."
  }
}

variable "guardduty_finding_publishing_frequency" {
  description = "Frequency of notifications sent for subsequent GuardDuty finding occurrences."
  type        = string
  default     = "FIFTEEN_MINUTES"

  validation {
    condition     = contains(["FIFTEEN_MINUTES", "ONE_HOUR", "SIX_HOURS"], var.guardduty_finding_publishing_frequency)
    error_message = "guardduty_finding_publishing_frequency must be one of FIFTEEN_MINUTES, ONE_HOUR, or SIX_HOURS."
  }
}

variable "enable_security_hub" {
  description = "Opt-in toggle to enable AWS Security Hub with the AWS Foundational Security Best Practices standard. Disabled by default because Security Hub incurs ongoing AWS charges."
  type        = bool
  default     = false

  validation {
    condition     = contains([true, false], var.enable_security_hub)
    error_message = "enable_security_hub must be a boolean."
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
