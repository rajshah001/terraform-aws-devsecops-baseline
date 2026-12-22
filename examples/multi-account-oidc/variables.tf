variable "aws_region" {
  description = "AWS region for the example."
  type        = string
  default     = "us-east-1"

  validation {
    condition     = can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]$", var.aws_region))
    error_message = "aws_region must be a valid AWS region identifier."
  }
}

variable "name_prefix" {
  description = "Resource name prefix for the deploy-account roles."
  type        = string
  default     = "acme-prod"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,30}[a-z0-9]$", var.name_prefix))
    error_message = "name_prefix must be 3-32 characters of lowercase letters, numbers, and hyphens."
  }
}

variable "github_repository" {
  description = "Single GitHub repository ('owner/repo') permitted to assume the GitHub Actions OIDC IAM role that starts the hop chain."
  type        = string
  default     = "example-org/example-infrastructure"

  validation {
    condition     = can(regex("^[A-Za-z0-9](?:[A-Za-z0-9-]{0,37}[A-Za-z0-9])?/[A-Za-z0-9._-]{1,100}$", var.github_repository)) && !strcontains(var.github_repository, "..")
    error_message = "github_repository must be a single repository in 'owner/repo' format without wildcards."
  }
}

variable "allowed_sub_suffixes" {
  description = "List of GitHub OIDC 'sub' claim suffixes appended after 'repo:<owner>/<repo>:' permitted to assume the GitHub Actions OIDC IAM role."
  type        = list(string)
  default     = ["ref:refs/heads/main"]
}

variable "create_oidc_provider" {
  description = "Whether to create the account-level GitHub Actions OIDC identity provider in the deploy account. Set to false and provide existing_oidc_provider_arn if the provider already exists."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.create_oidc_provider)
    error_message = "create_oidc_provider must be a boolean."
  }
}

variable "existing_oidc_provider_arn" {
  description = "ARN of an existing GitHub Actions OIDC provider in the deploy account. Required when create_oidc_provider is false."
  type        = string
  default     = null

  validation {
    condition     = var.existing_oidc_provider_arn == null ? true : can(regex("^arn:aws[a-z-]*:iam::[0-9]{12}:oidc-provider/token\\.actions\\.githubusercontent\\.com$", var.existing_oidc_provider_arn))
    error_message = "existing_oidc_provider_arn must be null or a valid IAM OIDC provider ARN for token.actions.githubusercontent.com."
  }
}

variable "target_account_id" {
  description = "AWS account ID of the target account the workflow deploys into."
  type        = string
  default     = "222222222222"

  validation {
    condition     = can(regex("^[0-9]{12}$", var.target_account_id))
    error_message = "target_account_id must be a 12-digit AWS account ID."
  }
}

variable "target_assume_role_name" {
  description = "Name of the existing role in the target account that OpenTofu assumes to create the target role."
  type        = string
  default     = "OrganizationAccountAccessRole"

  validation {
    condition     = can(regex("^[A-Za-z0-9+=,.@_-]{1,64}$", var.target_assume_role_name))
    error_message = "target_assume_role_name must be 1-64 valid IAM role name characters."
  }
}

variable "target_role_arn" {
  description = "ARN of the role this configuration creates in the target account. The deploy-account hop role is allowed to assume only this ARN."
  type        = string
  default     = "arn:aws:iam::222222222222:role/acme-prod-github-deploy"

  validation {
    condition     = can(regex("^arn:aws[a-z-]*:iam::[0-9]{12}:role/[A-Za-z0-9+=,.@_-]{1,64}$", var.target_role_arn))
    error_message = "target_role_arn must be an IAM role ARN whose role name is 1-64 valid IAM role name characters."
  }
}

variable "external_id" {
  description = "External ID the hop role must present (sts:ExternalId) to assume the target role."
  type        = string
  default     = "deploy-from-acme-prod"

  validation {
    condition     = length(trimspace(var.external_id)) > 0
    error_message = "external_id must not be empty."
  }
}

variable "target_policy_arns" {
  description = "Optional set of IAM policy ARNs to attach to the target-account role. Empty by default for least privilege."
  type        = set(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.target_policy_arns : can(regex("^arn:aws[a-z-]*:iam::([0-9]{12}|aws):policy/.+$", arn))])
    error_message = "Every entry in target_policy_arns must be a valid IAM policy ARN."
  }
}

variable "tags" {
  description = "Common tags applied to all resources created by this example."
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
