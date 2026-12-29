variable "name_prefix" {
  description = "Prefix applied to GitHub Actions OIDC resource names when explicit names are not set."
  type        = string
  default     = "devsecops-baseline"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,30}[a-z0-9]$", var.name_prefix))
    error_message = "name_prefix must be 3-32 characters of lowercase letters, numbers, and hyphens, starting and ending with an alphanumeric character."
  }
}

variable "github_repository" {
  description = "Single GitHub repository in 'owner/repo' format allowed to assume the IAM role. Org-wide and account-wide wildcards are forbidden."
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

variable "allowed_sub_suffixes" {
  description = "List of GitHub OIDC 'sub' claim suffixes appended after 'repo:<owner>/<repo>:' (for example, 'ref:refs/heads/main' or 'environment:production')."
  type        = list(string)
  default     = ["ref:refs/heads/main"]

  validation {
    condition = (
      length(var.allowed_sub_suffixes) >= 1
      && alltrue([
        for s in var.allowed_sub_suffixes :
        can(regex("^(ref:refs/(heads|tags)/[A-Za-z0-9._/*-]+|environment:[A-Za-z0-9._ -]+|pull_request|\\*)$", s))
      ])
    )
    error_message = "Each allowed_sub_suffixes entry must be a valid GitHub OIDC subject suffix (ref:refs/heads/..., ref:refs/tags/..., environment:..., pull_request, or * scoped inside the single repository); wildcard entries additionally require allow_wildcard_subjects = true."
  }
}

variable "allow_wildcard_subjects" {
  description = "Explicit opt-in required to use '*' or '?' wildcard characters inside allowed_sub_suffixes (for example the repository-wide '*' or 'ref:refs/heads/*'). Wildcards never widen scope beyond the single configured github_repository; org-wide and account-wide subjects are rejected outright."
  type        = bool
  default     = false

  validation {
    condition     = contains([true, false], var.allow_wildcard_subjects)
    error_message = "allow_wildcard_subjects must be a boolean."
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

variable "role_name" {
  description = "Optional explicit IAM role name for GitHub Actions OIDC. Defaults to '<name_prefix>-github-actions-oidc'."
  type        = string
  default     = null

  validation {
    condition     = var.role_name == null ? true : can(regex("^[A-Za-z0-9+=,.@_-]{1,64}$", var.role_name))
    error_message = "role_name must be null or 1-64 valid IAM role name characters."
  }
}

variable "max_session_duration" {
  description = "Maximum session duration in seconds for assumed GitHub Actions OIDC role sessions (3600-43200)."
  type        = number
  default     = 3600

  validation {
    condition     = var.max_session_duration >= 3600 && var.max_session_duration <= 43200 && floor(var.max_session_duration) == var.max_session_duration
    error_message = "max_session_duration must be a whole number between 3600 and 43200 seconds."
  }
}

variable "permissions_boundary_arn" {
  description = "Optional IAM policy ARN to attach as a permissions boundary on the GitHub Actions OIDC role."
  type        = string
  default     = null

  validation {
    condition     = var.permissions_boundary_arn == null ? true : can(regex("^arn:aws[a-z-]*:iam::([0-9]{12}|aws):policy/.+$", var.permissions_boundary_arn))
    error_message = "permissions_boundary_arn must be null or a valid IAM policy ARN."
  }
}

variable "managed_policy_arns" {
  description = "Optional set of IAM managed policy ARNs to attach to the GitHub Actions OIDC role. Empty by default for least privilege."
  type        = set(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.managed_policy_arns : can(regex("^arn:aws[a-z-]*:iam::([0-9]{12}|aws):policy/.+$", arn))])
    error_message = "Every entry in managed_policy_arns must be a valid IAM policy ARN."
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
