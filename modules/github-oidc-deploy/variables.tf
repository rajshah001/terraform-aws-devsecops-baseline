variable "name_prefix" {
  description = "Prefix applied to the GitHub Actions OIDC deploy role names."
  type        = string
  default     = "devsecops-baseline"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,30}[a-z0-9]$", var.name_prefix))
    error_message = "name_prefix must be 3-32 characters of lowercase letters, numbers, and hyphens, starting and ending with an alphanumeric character."
  }
}

variable "github_repository" {
  description = "Single GitHub repository in exact 'owner/repo' format allowed to assume the deploy roles. Wildcards are forbidden; deploy this module once per AWS account and environment."
  type        = string
  nullable    = false

  validation {
    condition = (
      can(regex("^[A-Za-z0-9](?:[A-Za-z0-9-]{0,37}[A-Za-z0-9])?/[A-Za-z0-9._-]{1,100}$", var.github_repository))
      && !strcontains(var.github_repository, "..")
      && !contains([".", ".."], split("/", var.github_repository)[1])
    )
    error_message = "github_repository must be a single GitHub repository in exact 'owner/repo' format without wildcards or path traversal."
  }
}

variable "plan_branches" {
  description = "Protected branches whose pushes may assume the read-only plan role. Each entry becomes one exact 'repo:<owner>/<repo>:ref:refs/heads/<branch>' subject; wildcards are forbidden."
  type        = set(string)
  default     = ["main"]

  validation {
    condition = (
      length(var.plan_branches) >= 1
      && alltrue([
        for branch in var.plan_branches :
        can(regex("^[A-Za-z0-9_](?:[A-Za-z0-9_./-]{0,126}[A-Za-z0-9_])?$", branch))
        && !strcontains(branch, "..")
        && !strcontains(branch, "//")
        && !strcontains(branch, "/.")
      ])
    )
    error_message = "plan_branches must contain at least one exact branch name of letters, numbers, '_', '.', '/', and '-' without wildcards."
  }
}

variable "apply_environment" {
  description = "GitHub Environment whose jobs may assume the apply role. The only trusted apply subject is the exact 'repo:<owner>/<repo>:environment:<apply_environment>' claim, so protect the environment in GitHub with required reviewers or a wait timer."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[A-Za-z0-9][A-Za-z0-9_-]{0,63}$", var.apply_environment))
    error_message = "apply_environment must be 1-64 characters of letters, numbers, hyphens, and underscores without wildcards or additional claim segments."
  }
}

variable "create_oidc_provider" {
  description = "Whether to create the account-level GitHub Actions OIDC identity provider (https://token.actions.githubusercontent.com). Set to false and provide existing_oidc_provider_arn if the provider already exists in this AWS account."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.create_oidc_provider)
    error_message = "create_oidc_provider must be a boolean."
  }
}

variable "existing_oidc_provider_arn" {
  description = "ARN of an existing GitHub Actions OIDC provider in this AWS account. Required when create_oidc_provider is false."
  type        = string
  default     = null

  validation {
    condition     = var.existing_oidc_provider_arn == null ? true : can(regex("^arn:aws[a-z-]*:iam::[0-9]{12}:oidc-provider/token\\.actions\\.githubusercontent\\.com$", var.existing_oidc_provider_arn))
    error_message = "existing_oidc_provider_arn must be null or a valid IAM OIDC provider ARN for token.actions.githubusercontent.com."
  }
}

variable "thumbprint_list" {
  description = "List of SHA-1 root CA certificate thumbprints for token.actions.githubusercontent.com."
  type        = list(string)
  default = [
    "6938fd4d98bab03faadb97b34396831e3780aea1",
    "1c58a3a8518e8759bf075b76b750d4f2df264fcd",
  ]

  validation {
    condition     = length(var.thumbprint_list) >= 1 && alltrue([for t in var.thumbprint_list : can(regex("^[0-9a-fA-F]{40}$", t))])
    error_message = "thumbprint_list must contain at least one 40-character hexadecimal SHA-1 thumbprint."
  }
}

variable "max_session_duration" {
  description = "Maximum session duration in seconds for sessions assumed through both deploy roles (3600-43200)."
  type        = number
  default     = 3600

  validation {
    condition     = var.max_session_duration >= 3600 && var.max_session_duration <= 43200 && floor(var.max_session_duration) == var.max_session_duration
    error_message = "max_session_duration must be a whole number between 3600 and 43200 seconds."
  }
}

variable "permissions_boundary_arn" {
  description = "Optional IAM policy ARN attached as a permissions boundary on both deploy roles."
  type        = string
  default     = null

  validation {
    condition     = var.permissions_boundary_arn == null ? true : can(regex("^arn:aws[a-z-]*:iam::([0-9]{12}|aws):policy/.+$", var.permissions_boundary_arn))
    error_message = "permissions_boundary_arn must be null or a valid IAM policy ARN."
  }
}

variable "plan_managed_policy_arns" {
  description = "IAM managed policy ARNs attached to the plan role. Must stay read-only. When empty, the AWS-managed ReadOnlyAccess policy is attached; pass a narrower read-only policy for tighter least privilege."
  type        = set(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.plan_managed_policy_arns : can(regex("^arn:aws[a-z-]*:iam::([0-9]{12}|aws):policy/.+$", arn))])
    error_message = "Every entry in plan_managed_policy_arns must be a valid IAM policy ARN."
  }
}

variable "apply_managed_policy_arns" {
  description = "Optional set of IAM managed policy ARNs attached to the apply role. Empty by default for least privilege."
  type        = set(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.apply_managed_policy_arns : can(regex("^arn:aws[a-z-]*:iam::([0-9]{12}|aws):policy/.+$", arn))])
    error_message = "Every entry in apply_managed_policy_arns must be a valid IAM policy ARN."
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
