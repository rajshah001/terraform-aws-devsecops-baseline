# ------------------------------------------------------------------------------
# Common Settings
# ------------------------------------------------------------------------------

variable "aws_region" {
  description = "AWS region to deploy regional baseline resources into. When null, the AWS provider resolves the region from AWS_REGION or the active AWS profile."
  type        = string
  default     = null

  validation {
    condition     = var.aws_region == null ? true : can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]$", var.aws_region))
    error_message = "aws_region must be null or a valid AWS region identifier (for example, us-east-1 or eu-west-2)."
  }
}

variable "name_prefix" {
  description = "Prefix applied to baseline resource names across all enabled modules."
  type        = string
  default     = "devsecops-baseline"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,30}[a-z0-9]$", var.name_prefix))
    error_message = "name_prefix must be 3-32 characters of lowercase letters, numbers, and hyphens, starting and ending with an alphanumeric character."
  }
}

variable "kms_deletion_window_in_days" {
  description = "Waiting period in days before module-managed KMS keys are deleted after destruction."
  type        = number
  default     = 30

  validation {
    condition     = var.kms_deletion_window_in_days >= 7 && var.kms_deletion_window_in_days <= 30 && floor(var.kms_deletion_window_in_days) == var.kms_deletion_window_in_days
    error_message = "kms_deletion_window_in_days must be a whole number between 7 and 30."
  }
}

variable "tags" {
  description = "Common tags applied to every taggable resource created by enabled modules."
  type        = map(string)
  default = {
    ManagedBy = "terraform"
    Baseline  = "devsecops"
  }

  validation {
    condition     = alltrue([for k, v in var.tags : length(k) >= 1 && length(k) <= 128 && length(v) <= 256])
    error_message = "Tag keys must be 1-128 characters and tag values must be at most 256 characters."
  }
}

# ------------------------------------------------------------------------------
# Module Opt-In Toggles
# ------------------------------------------------------------------------------

variable "enable_aws_config" {
  description = "Enable the aws-config module (configuration recorder, delivery channel, encrypted S3 bucket)."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.enable_aws_config)
    error_message = "enable_aws_config must be a boolean."
  }
}

variable "enable_security_baseline" {
  description = "Enable the security-baseline module (S3 account public access block, EBS default encryption, VPC Flow Logs, optional GuardDuty and Security Hub)."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.enable_security_baseline)
    error_message = "enable_security_baseline must be a boolean."
  }
}

variable "enable_guardduty" {
  description = "Opt-in toggle to enable AWS GuardDuty inside the security-baseline module. Default false because GuardDuty incurs ongoing AWS charges."
  type        = bool
  default     = false

  validation {
    condition     = contains([true, false], var.enable_guardduty)
    error_message = "enable_guardduty must be a boolean."
  }
}

variable "enable_security_hub" {
  description = "Opt-in toggle to enable AWS Security Hub (AWS Foundational Security Best Practices only) inside the security-baseline module. Default false because Security Hub incurs ongoing AWS charges."
  type        = bool
  default     = false

  validation {
    condition     = contains([true, false], var.enable_security_hub)
    error_message = "enable_security_hub must be a boolean."
  }
}

variable "enable_ssm_patching" {
  description = "Enable the ssm-patching module (patch baseline, maintenance window, tag target, AWS-RunPatchBaseline task)."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.enable_ssm_patching)
    error_message = "enable_ssm_patching must be a boolean."
  }
}

variable "enable_github_actions_oidc" {
  description = "Enable the github-actions-oidc module (OIDC provider for token.actions.githubusercontent.com and repo-scoped IAM role)."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.enable_github_actions_oidc)
    error_message = "enable_github_actions_oidc must be a boolean."
  }
}

variable "enable_kms" {
  description = "Enable the kms module (customer-managed KMS key and alias with a least-privilege key policy). Default false because KMS keys incur a monthly charge."
  type        = bool
  default     = false

  validation {
    condition     = contains([true, false], var.enable_kms)
    error_message = "enable_kms must be a boolean."
  }
}

# ------------------------------------------------------------------------------
# AWS Config Module Inputs
# ------------------------------------------------------------------------------

variable "config_bucket_name" {
  description = "Optional explicit S3 bucket name for AWS Config delivery."
  type        = string
  default     = null

  validation {
    condition     = var.config_bucket_name == null ? true : can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", var.config_bucket_name))
    error_message = "config_bucket_name must be null or a valid 3-63 character S3 bucket name."
  }
}

variable "config_bucket_force_destroy" {
  description = "Whether Terraform may delete the AWS Config S3 bucket when non-empty. Keep false in production."
  type        = bool
  default     = false

  validation {
    condition     = contains([true, false], var.config_bucket_force_destroy)
    error_message = "config_bucket_force_destroy must be a boolean."
  }
}

variable "config_s3_key_prefix" {
  description = "Optional S3 key prefix for AWS Config delivery objects."
  type        = string
  default     = null

  validation {
    condition     = var.config_s3_key_prefix == null ? true : can(regex("^[A-Za-z0-9/_-]{1,128}$", var.config_s3_key_prefix))
    error_message = "config_s3_key_prefix must be null or 1-128 alphanumeric, slash, underscore, or hyphen characters."
  }
}

variable "config_log_retention_days" {
  description = "Days to retain AWS Config delivery objects and noncurrent versions in S3."
  type        = number
  default     = 365

  validation {
    condition     = var.config_log_retention_days >= 30 && var.config_log_retention_days <= 3650 && floor(var.config_log_retention_days) == var.config_log_retention_days
    error_message = "config_log_retention_days must be a whole number between 30 and 3650."
  }
}

variable "config_kms_key_arn" {
  description = "Optional existing KMS key ARN for AWS Config S3 encryption."
  type        = string
  default     = null

  validation {
    condition     = var.config_kms_key_arn == null ? true : can(regex("^arn:aws[a-z-]*:kms:[a-z0-9-]+:[0-9]{12}:key/[A-Za-z0-9-]+$", var.config_kms_key_arn))
    error_message = "config_kms_key_arn must be null or a valid AWS KMS key ARN."
  }
}

variable "config_include_global_resource_types" {
  description = "Whether AWS Config records global IAM resources in this region. Set true in only one primary region per account."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.config_include_global_resource_types)
    error_message = "config_include_global_resource_types must be a boolean."
  }
}

variable "config_recording_frequency" {
  description = "AWS Config recording frequency (CONTINUOUS or DAILY)."
  type        = string
  default     = "CONTINUOUS"

  validation {
    condition     = contains(["CONTINUOUS", "DAILY"], var.config_recording_frequency)
    error_message = "config_recording_frequency must be either CONTINUOUS or DAILY."
  }
}

variable "config_delivery_frequency" {
  description = "AWS Config snapshot delivery frequency."
  type        = string
  default     = "TwentyFour_Hours"

  validation {
    condition = contains([
      "One_Hour",
      "Three_Hours",
      "Six_Hours",
      "Twelve_Hours",
      "TwentyFour_Hours",
    ], var.config_delivery_frequency)
    error_message = "config_delivery_frequency must be one of One_Hour, Three_Hours, Six_Hours, Twelve_Hours, or TwentyFour_Hours."
  }
}

# ------------------------------------------------------------------------------
# Security Baseline Module Inputs
# ------------------------------------------------------------------------------

variable "enable_s3_account_public_access_block" {
  description = "Enable account-level S3 Block Public Access inside security-baseline."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.enable_s3_account_public_access_block)
    error_message = "enable_s3_account_public_access_block must be a boolean."
  }
}

variable "enable_ebs_encryption_by_default" {
  description = "Enable regional EBS encryption by default inside security-baseline."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.enable_ebs_encryption_by_default)
    error_message = "enable_ebs_encryption_by_default must be a boolean."
  }
}

variable "ebs_default_kms_key_arn" {
  description = "Optional custom KMS key ARN for regional default EBS encryption."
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
  description = "Set of VPC IDs in the target region to attach VPC Flow Logs to."
  type        = set(string)
  default     = []

  validation {
    condition     = alltrue([for id in var.vpc_ids : can(regex("^vpc-[0-9a-f]{8}([0-9a-f]{9})?$", id))])
    error_message = "Every entry in vpc_ids must be a valid AWS VPC ID."
  }
}

variable "flow_log_group_name" {
  description = "CloudWatch Log Group name for VPC Flow Logs."
  type        = string
  default     = "/aws/vpc/flow-logs"

  validation {
    condition     = can(regex("^[A-Za-z0-9._/#-]{1,512}$", var.flow_log_group_name))
    error_message = "flow_log_group_name must be 1-512 valid CloudWatch Log Group name characters."
  }
}

variable "flow_log_retention_days" {
  description = "CloudWatch Logs retention in days for VPC Flow Logs."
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
  description = "VPC Flow Logs traffic type (ACCEPT, REJECT, or ALL)."
  type        = string
  default     = "ALL"

  validation {
    condition     = contains(["ACCEPT", "REJECT", "ALL"], var.flow_log_traffic_type)
    error_message = "flow_log_traffic_type must be one of ACCEPT, REJECT, or ALL."
  }
}

variable "flow_logs_kms_key_arn" {
  description = "Optional existing KMS key ARN for encrypting the VPC Flow Logs CloudWatch Log Group."
  type        = string
  default     = null

  validation {
    condition     = var.flow_logs_kms_key_arn == null ? true : can(regex("^arn:aws[a-z-]*:kms:[a-z0-9-]+:[0-9]{12}:key/[A-Za-z0-9-]+$", var.flow_logs_kms_key_arn))
    error_message = "flow_logs_kms_key_arn must be null or a valid AWS KMS key ARN."
  }
}

variable "guardduty_finding_publishing_frequency" {
  description = "GuardDuty finding publishing frequency (FIFTEEN_MINUTES, ONE_HOUR, or SIX_HOURS)."
  type        = string
  default     = "FIFTEEN_MINUTES"

  validation {
    condition     = contains(["FIFTEEN_MINUTES", "ONE_HOUR", "SIX_HOURS"], var.guardduty_finding_publishing_frequency)
    error_message = "guardduty_finding_publishing_frequency must be one of FIFTEEN_MINUTES, ONE_HOUR, or SIX_HOURS."
  }
}

# ------------------------------------------------------------------------------
# SSM Patching Module Inputs
# ------------------------------------------------------------------------------

variable "ssm_operating_system" {
  description = "Operating system targeted by the SSM patch baseline."
  type        = string
  default     = "AMAZON_LINUX_2023"

  validation {
    condition = contains([
      "ALMA_LINUX",
      "AMAZON_LINUX",
      "AMAZON_LINUX_2",
      "AMAZON_LINUX_2022",
      "AMAZON_LINUX_2023",
      "CENTOS",
      "DEBIAN",
      "MACOS",
      "ORACLE_LINUX",
      "RASPBIAN",
      "REDHAT_ENTERPRISE_LINUX",
      "ROCKY_LINUX",
      "SUSE",
      "UBUNTU",
      "WINDOWS",
    ], var.ssm_operating_system)
    error_message = "ssm_operating_system must be a valid AWS SSM Patch Manager operating system identifier."
  }
}

variable "ssm_approve_after_days" {
  description = "Days after patch release before SSM automatically approves matching patches."
  type        = number
  default     = 7

  validation {
    condition     = var.ssm_approve_after_days >= 0 && var.ssm_approve_after_days <= 360 && floor(var.ssm_approve_after_days) == var.ssm_approve_after_days
    error_message = "ssm_approve_after_days must be a whole number between 0 and 360."
  }
}

variable "ssm_patch_schedule" {
  description = "Cron or rate expression for the SSM patching maintenance window."
  type        = string
  default     = "cron(0 3 ? * SUN *)"

  validation {
    condition     = can(regex("^(cron|rate)\\(.+\\)$", var.ssm_patch_schedule))
    error_message = "ssm_patch_schedule must be a valid AWS cron(...) or rate(...) expression."
  }
}

variable "ssm_schedule_timezone" {
  description = "IANA timezone identifier for the SSM maintenance window schedule."
  type        = string
  default     = "UTC"

  validation {
    condition     = can(regex("^[A-Za-z0-9_/+\\-]{1,64}$", var.ssm_schedule_timezone))
    error_message = "ssm_schedule_timezone must be a valid IANA timezone string."
  }
}

variable "ssm_window_duration_hours" {
  description = "Duration of the SSM maintenance window in hours (1-24)."
  type        = number
  default     = 3

  validation {
    condition     = var.ssm_window_duration_hours >= 1 && var.ssm_window_duration_hours <= 24 && floor(var.ssm_window_duration_hours) == var.ssm_window_duration_hours
    error_message = "ssm_window_duration_hours must be a whole number between 1 and 24."
  }
}

variable "ssm_window_cutoff_hours" {
  description = "Cutoff in hours before the end of the SSM maintenance window (0-23, must be less than ssm_window_duration_hours)."
  type        = number
  default     = 1

  validation {
    condition     = var.ssm_window_cutoff_hours >= 0 && var.ssm_window_cutoff_hours <= 23 && floor(var.ssm_window_cutoff_hours) == var.ssm_window_cutoff_hours
    error_message = "ssm_window_cutoff_hours must be a whole number between 0 and 23."
  }
}

variable "ssm_target_tag_key" {
  description = "EC2 instance tag key selecting instances for automated SSM patching."
  type        = string
  default     = "Patch Group"

  validation {
    condition     = length(var.ssm_target_tag_key) >= 1 && length(var.ssm_target_tag_key) <= 128 && !strcontains(var.ssm_target_tag_key, "*")
    error_message = "ssm_target_tag_key must be 1-128 characters without wildcards."
  }
}

variable "ssm_target_tag_values" {
  description = "EC2 instance tag values matching ssm_target_tag_key for automated SSM patching."
  type        = list(string)
  default     = ["devsecops-baseline"]

  validation {
    condition     = length(var.ssm_target_tag_values) >= 1 && alltrue([for v in var.ssm_target_tag_values : length(v) >= 1 && length(v) <= 256 && !strcontains(v, "*")])
    error_message = "ssm_target_tag_values must contain at least one non-empty value without wildcards."
  }
}

variable "ssm_patch_group" {
  description = "SSM patch group registered to the patch baseline."
  type        = string
  default     = "devsecops-baseline"

  validation {
    condition     = can(regex("^[A-Za-z0-9_.:/@+= -]{1,256}$", var.ssm_patch_group))
    error_message = "ssm_patch_group must be 1-256 valid AWS tag characters."
  }
}

variable "ssm_patch_operation" {
  description = "AWS-RunPatchBaseline Operation parameter (Scan or Install)."
  type        = string
  default     = "Install"

  validation {
    condition     = contains(["Scan", "Install"], var.ssm_patch_operation)
    error_message = "ssm_patch_operation must be either Scan or Install."
  }
}

variable "ssm_reboot_option" {
  description = "AWS-RunPatchBaseline RebootOption parameter (NoReboot or RebootIfNeeded)."
  type        = string
  default     = "NoReboot"

  validation {
    condition     = contains(["NoReboot", "RebootIfNeeded"], var.ssm_reboot_option)
    error_message = "ssm_reboot_option must be either NoReboot or RebootIfNeeded."
  }
}

# ------------------------------------------------------------------------------
# GitHub Actions OIDC Module Inputs
# ------------------------------------------------------------------------------

variable "github_repository" {
  description = "Single GitHub repository in exact 'owner/repo' format allowed to assume the GitHub Actions OIDC role. Required when enable_github_actions_oidc is true; wildcards are forbidden."
  type        = string
  default     = null

  validation {
    condition = var.github_repository == null ? true : (
      can(regex("^[A-Za-z0-9](?:[A-Za-z0-9-]{0,37}[A-Za-z0-9])?/[A-Za-z0-9._-]{1,100}$", var.github_repository))
      && !strcontains(var.github_repository, "..")
      && !contains([".", ".."], split("/", var.github_repository)[1])
    )
    error_message = "github_repository must be null or a single GitHub repository in exact 'owner/repo' format without wildcards."
  }
}

variable "github_allowed_sub_suffixes" {
  description = "List of GitHub OIDC 'sub' claim suffixes appended after 'repo:<owner>/<repo>:'."
  type        = list(string)
  default     = ["ref:refs/heads/main"]

  validation {
    condition = (
      length(var.github_allowed_sub_suffixes) >= 1
      && alltrue([
        for s in var.github_allowed_sub_suffixes :
        can(regex("^(ref:refs/(heads|tags)/[A-Za-z0-9._/*-]+|environment:[A-Za-z0-9._ -]+|pull_request|\\*)$", s))
      ])
    )
    error_message = "Each github_allowed_sub_suffixes entry must be a valid GitHub OIDC subject suffix."
  }
}

variable "github_create_oidc_provider" {
  description = "Whether to create the account-level GitHub Actions OIDC identity provider."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.github_create_oidc_provider)
    error_message = "github_create_oidc_provider must be a boolean."
  }
}

variable "github_existing_oidc_provider_arn" {
  description = "Existing GitHub Actions OIDC provider ARN when github_create_oidc_provider is false."
  type        = string
  default     = null

  validation {
    condition     = var.github_existing_oidc_provider_arn == null ? true : can(regex("^arn:aws[a-z-]*:iam::[0-9]{12}:oidc-provider/token\\.actions\\.githubusercontent\\.com$", var.github_existing_oidc_provider_arn))
    error_message = "github_existing_oidc_provider_arn must be null or a valid IAM OIDC provider ARN for token.actions.githubusercontent.com."
  }
}

variable "github_role_name" {
  description = "Optional explicit IAM role name for GitHub Actions OIDC."
  type        = string
  default     = null

  validation {
    condition     = var.github_role_name == null ? true : can(regex("^[A-Za-z0-9+=,.@_-]{1,64}$", var.github_role_name))
    error_message = "github_role_name must be null or 1-64 valid IAM role name characters."
  }
}

variable "github_max_session_duration" {
  description = "Maximum session duration in seconds for the GitHub Actions OIDC IAM role (3600-43200)."
  type        = number
  default     = 3600

  validation {
    condition     = var.github_max_session_duration >= 3600 && var.github_max_session_duration <= 43200 && floor(var.github_max_session_duration) == var.github_max_session_duration
    error_message = "github_max_session_duration must be a whole number between 3600 and 43200 seconds."
  }
}

variable "github_permissions_boundary_arn" {
  description = "Optional IAM permissions boundary policy ARN for the GitHub Actions OIDC IAM role."
  type        = string
  default     = null

  validation {
    condition     = var.github_permissions_boundary_arn == null ? true : can(regex("^arn:aws[a-z-]*:iam::([0-9]{12}|aws):policy/.+$", var.github_permissions_boundary_arn))
    error_message = "github_permissions_boundary_arn must be null or a valid IAM policy ARN."
  }
}

variable "github_managed_policy_arns" {
  description = "Optional set of IAM managed policy ARNs attached to the GitHub Actions OIDC IAM role."
  type        = set(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.github_managed_policy_arns : can(regex("^arn:aws[a-z-]*:iam::([0-9]{12}|aws):policy/.+$", arn))])
    error_message = "Every entry in github_managed_policy_arns must be a valid IAM policy ARN."
  }
}

# ------------------------------------------------------------------------------
# KMS Module Inputs
# ------------------------------------------------------------------------------

variable "kms_alias_suffix" {
  description = "Suffix appended to '<name_prefix>-' to form the KMS alias name and key Name tag."
  type        = string
  default     = "workloads"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{0,61}[a-z0-9]$", var.kms_alias_suffix))
    error_message = "kms_alias_suffix must be 2-63 characters of lowercase letters, numbers, and hyphens, starting and ending with an alphanumeric character."
  }
}

variable "kms_key_administrator_arns" {
  description = "Set of IAM role or user ARNs allowed to administer the KMS key. Empty by default, which adds no administrator statement to the key policy."
  type        = set(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.kms_key_administrator_arns : can(regex("^arn:aws[a-z-]*:iam::[0-9]{12}:(role|user)/[A-Za-z0-9+=,.@_/-]+$", arn))])
    error_message = "Every entry in kms_key_administrator_arns must be a valid IAM role or user ARN without wildcards."
  }
}

variable "kms_key_user_arns" {
  description = "Set of IAM role or user ARNs allowed to use the KMS key for cryptographic operations. Empty by default, which adds no user statement to the key policy."
  type        = set(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.kms_key_user_arns : can(regex("^arn:aws[a-z-]*:iam::[0-9]{12}:(role|user)/[A-Za-z0-9+=,.@_/-]+$", arn))])
    error_message = "Every entry in kms_key_user_arns must be a valid IAM role or user ARN without wildcards."
  }
}

variable "kms_allowed_via_services" {
  description = "Optional set of AWS service endpoints (for example, 's3.us-east-1.amazonaws.com') through which kms_key_user_arns may use the KMS key."
  type        = set(string)
  default     = []

  validation {
    condition     = alltrue([for service in var.kms_allowed_via_services : can(regex("^[a-z0-9-]+(\\.[a-z0-9-]+)+$", service))])
    error_message = "Every entry in kms_allowed_via_services must be a lowercase AWS service endpoint such as s3.us-east-1.amazonaws.com, without wildcards."
  }
}

variable "kms_rotation_period_in_days" {
  description = "Rotation period in days for the KMS key, whose automatic rotation is always enabled (90-2560)."
  type        = number
  default     = 365

  validation {
    condition     = var.kms_rotation_period_in_days >= 90 && var.kms_rotation_period_in_days <= 2560 && floor(var.kms_rotation_period_in_days) == var.kms_rotation_period_in_days
    error_message = "kms_rotation_period_in_days must be a whole number between 90 and 2560 days."
  }
}

variable "kms_is_enabled" {
  description = "Whether the KMS key is enabled. Set to false to temporarily disable the key without deleting it."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.kms_is_enabled)
    error_message = "kms_is_enabled must be a boolean."
  }
}
