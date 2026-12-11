variable "name_prefix" {
  description = "Prefix applied to SSM patching resource names (patch baseline, maintenance window, IAM role)."
  type        = string
  default     = "devsecops-baseline"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,30}[a-z0-9]$", var.name_prefix))
    error_message = "name_prefix must be 3-32 characters of lowercase letters, numbers, and hyphens, starting and ending with an alphanumeric character."
  }
}

variable "patch_baseline_name" {
  description = "Optional explicit name for the SSM patch baseline. Defaults to '<name_prefix>-patch-baseline'."
  type        = string
  default     = null

  validation {
    condition     = var.patch_baseline_name == null ? true : can(regex("^[A-Za-z0-9_.-]{3,128}$", var.patch_baseline_name))
    error_message = "patch_baseline_name must be null or 3-128 characters of letters, numbers, dots, underscores, or hyphens."
  }
}

variable "patch_baseline_description" {
  description = "Description for the SSM patch baseline."
  type        = string
  default     = "DevSecOps baseline automated security patch baseline"

  validation {
    condition     = length(var.patch_baseline_description) >= 1 && length(var.patch_baseline_description) <= 1024
    error_message = "patch_baseline_description must be between 1 and 1024 characters."
  }
}

variable "operating_system" {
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
    ], var.operating_system)
    error_message = "operating_system must be a valid AWS SSM Patch Manager operating system identifier."
  }
}

variable "approve_after_days" {
  description = "Number of days after patch release before matching patches are automatically approved."
  type        = number
  default     = 7

  validation {
    condition     = var.approve_after_days >= 0 && var.approve_after_days <= 360 && floor(var.approve_after_days) == var.approve_after_days
    error_message = "approve_after_days must be a whole number between 0 and 360."
  }
}

variable "compliance_level" {
  description = "Compliance severity level assigned to patches approved by this baseline."
  type        = string
  default     = "CRITICAL"

  validation {
    condition     = contains(["CRITICAL", "HIGH", "MEDIUM", "LOW", "INFORMATIONAL", "UNSPECIFIED"], var.compliance_level)
    error_message = "compliance_level must be one of CRITICAL, HIGH, MEDIUM, LOW, INFORMATIONAL, or UNSPECIFIED."
  }
}

variable "enable_non_security" {
  description = "Whether the approval rule also approves non-security updates (applicable to Linux OS baselines)."
  type        = bool
  default     = false

  validation {
    condition     = contains([true, false], var.enable_non_security)
    error_message = "enable_non_security must be a boolean."
  }
}

variable "patch_filters" {
  description = "List of SSM patch filter key/value objects for the approval rule. Defaults target Amazon Linux security updates."
  type = list(object({
    key    = string
    values = list(string)
  }))
  default = [
    {
      key    = "PRODUCT"
      values = ["*"]
    },
    {
      key    = "CLASSIFICATION"
      values = ["Security"]
    },
    {
      key    = "SEVERITY"
      values = ["Critical", "Important"]
    },
  ]

  validation {
    condition     = length(var.patch_filters) >= 1 && alltrue([for f in var.patch_filters : length(f.key) > 0 && length(f.values) > 0])
    error_message = "patch_filters must contain at least one filter with a non-empty key and non-empty values list."
  }
}

variable "register_patch_group" {
  description = "Whether to register the patch baseline with patch_group via aws_ssm_patch_group."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.register_patch_group)
    error_message = "register_patch_group must be a boolean."
  }
}

variable "patch_group" {
  description = "Name of the SSM patch group registered to this baseline. Instances tagged 'Patch Group'=<patch_group> receive this baseline."
  type        = string
  default     = "devsecops-baseline"

  validation {
    condition     = can(regex("^[A-Za-z0-9_.:/@+= -]{1,256}$", var.patch_group))
    error_message = "patch_group must be 1-256 valid AWS tag characters."
  }
}

variable "schedule" {
  description = "Schedule expression (cron or rate) for the SSM maintenance window."
  type        = string
  default     = "cron(0 3 ? * SUN *)"

  validation {
    condition     = can(regex("^(cron|rate)\\(.+\\)$", var.schedule))
    error_message = "schedule must be a valid AWS cron(...) or rate(...) expression."
  }
}

variable "schedule_timezone" {
  description = "IANA timezone identifier for the maintenance window schedule."
  type        = string
  default     = "UTC"

  validation {
    condition     = can(regex("^[A-Za-z0-9_/+\\-]{1,64}$", var.schedule_timezone))
    error_message = "schedule_timezone must be a valid IANA timezone string (for example, UTC or America/New_York)."
  }
}

variable "window_duration_hours" {
  description = "Duration of the maintenance window in hours (1-24)."
  type        = number
  default     = 3

  validation {
    condition     = var.window_duration_hours >= 1 && var.window_duration_hours <= 24 && floor(var.window_duration_hours) == var.window_duration_hours
    error_message = "window_duration_hours must be a whole number between 1 and 24."
  }
}

variable "window_cutoff_hours" {
  description = "Number of hours before the end of the maintenance window when SSM stops scheduling new tasks (must be less than window_duration_hours)."
  type        = number
  default     = 1

  validation {
    condition     = var.window_cutoff_hours >= 0 && var.window_cutoff_hours <= 23 && floor(var.window_cutoff_hours) == var.window_cutoff_hours
    error_message = "window_cutoff_hours must be a whole number between 0 and 23."
  }
}

variable "maintenance_window_enabled" {
  description = "Whether the SSM maintenance window is enabled."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.maintenance_window_enabled)
    error_message = "maintenance_window_enabled must be a boolean."
  }
}

variable "target_tag_key" {
  description = "EC2 instance tag key used to select instances for the maintenance window target and IAM SendCommand condition."
  type        = string
  default     = "Patch Group"

  validation {
    condition     = length(var.target_tag_key) >= 1 && length(var.target_tag_key) <= 128 && !strcontains(var.target_tag_key, "*")
    error_message = "target_tag_key must be 1-128 characters and must not contain wildcards."
  }
}

variable "target_tag_values" {
  description = "List of EC2 instance tag values matching target_tag_key that are targeted for automated patching."
  type        = list(string)
  default     = ["devsecops-baseline"]

  validation {
    condition     = length(var.target_tag_values) >= 1 && alltrue([for v in var.target_tag_values : length(v) >= 1 && length(v) <= 256 && !strcontains(v, "*")])
    error_message = "target_tag_values must contain at least one non-empty value (1-256 chars) without wildcards."
  }
}

variable "patch_operation" {
  description = "Operation parameter passed to AWS-RunPatchBaseline (Scan or Install)."
  type        = string
  default     = "Install"

  validation {
    condition     = contains(["Scan", "Install"], var.patch_operation)
    error_message = "patch_operation must be either Scan or Install."
  }
}

variable "reboot_option" {
  description = "RebootOption parameter passed to AWS-RunPatchBaseline (NoReboot or RebootIfNeeded)."
  type        = string
  default     = "NoReboot"

  validation {
    condition     = contains(["NoReboot", "RebootIfNeeded"], var.reboot_option)
    error_message = "reboot_option must be either NoReboot or RebootIfNeeded."
  }
}

variable "max_concurrency" {
  description = "Maximum number or percentage of targets that run the patching task in parallel (for example, '25%' or '2')."
  type        = string
  default     = "25%"

  validation {
    condition     = can(regex("^([1-9][0-9]*|[1-9][0-9]?%|100%)$", var.max_concurrency))
    error_message = "max_concurrency must be a positive integer or a percentage from 1% to 100%."
  }
}

variable "max_errors" {
  description = "Maximum number or percentage of errors allowed before the maintenance window task stops (for example, '10%' or '1')."
  type        = string
  default     = "10%"

  validation {
    condition     = can(regex("^([0-9]+|[0-9]{1,2}%|100%)$", var.max_errors))
    error_message = "max_errors must be a non-negative integer or a percentage from 0% to 100%."
  }
}

variable "task_priority" {
  description = "Execution priority of the patching task within the maintenance window (0 is highest)."
  type        = number
  default     = 1

  validation {
    condition     = var.task_priority >= 0 && var.task_priority <= 1000 && floor(var.task_priority) == var.task_priority
    error_message = "task_priority must be a whole number between 0 and 1000."
  }
}

variable "command_timeout_seconds" {
  description = "Timeout in seconds for the AWS-RunPatchBaseline command invocation."
  type        = number
  default     = 600

  validation {
    condition     = var.command_timeout_seconds >= 30 && var.command_timeout_seconds <= 172800 && floor(var.command_timeout_seconds) == var.command_timeout_seconds
    error_message = "command_timeout_seconds must be a whole number between 30 and 172800."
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
