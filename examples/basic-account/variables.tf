variable "aws_region" {
  description = "AWS region for the example DevSecOps baseline deployment."
  type        = string
  default     = "us-east-1"

  validation {
    condition     = can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]$", var.aws_region))
    error_message = "aws_region must be a valid AWS region identifier."
  }
}

variable "name_prefix" {
  description = "Resource name prefix for the example account baseline."
  type        = string
  default     = "acme-prod"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,30}[a-z0-9]$", var.name_prefix))
    error_message = "name_prefix must be 3-32 characters of lowercase letters, numbers, and hyphens."
  }
}

variable "vpc_ids" {
  description = "VPC IDs in the target region to attach KMS-encrypted VPC Flow Logs to."
  type        = set(string)
  default     = ["vpc-0123456789abcdef0"]

  validation {
    condition     = alltrue([for id in var.vpc_ids : can(regex("^vpc-[0-9a-f]{8}([0-9a-f]{9})?$", id))])
    error_message = "Every entry in vpc_ids must be a valid AWS VPC ID."
  }
}

variable "github_repository" {
  description = "Single GitHub repository ('owner/repo') permitted to assume the GitHub Actions OIDC IAM role."
  type        = string
  default     = "example-org/example-infrastructure"

  validation {
    condition     = can(regex("^[A-Za-z0-9](?:[A-Za-z0-9-]{0,37}[A-Za-z0-9])?/[A-Za-z0-9._-]{1,100}$", var.github_repository)) && !strcontains(var.github_repository, "..")
    error_message = "github_repository must be a single repository in 'owner/repo' format without wildcards."
  }
}

variable "enable_guardduty" {
  description = "Opt-in toggle to enable AWS GuardDuty (incurs AWS service charges)."
  type        = bool
  default     = false

  validation {
    condition     = contains([true, false], var.enable_guardduty)
    error_message = "enable_guardduty must be a boolean."
  }
}

variable "enable_security_hub" {
  description = "Opt-in toggle to enable AWS Security Hub with AWS Foundational Security Best Practices (incurs AWS service charges)."
  type        = bool
  default     = false

  validation {
    condition     = contains([true, false], var.enable_security_hub)
    error_message = "enable_security_hub must be a boolean."
  }
}

variable "tags" {
  description = "Common tags applied across all baseline resources."
  type        = map(string)
  default = {
    Environment = "production"
    ManagedBy   = "opentofu"
    Baseline    = "devsecops"
  }

  validation {
    condition     = alltrue([for k, v in var.tags : length(k) >= 1 && length(k) <= 128 && length(v) <= 256])
    error_message = "Tag keys must be 1-128 characters and tag values must be at most 256 characters."
  }
}
