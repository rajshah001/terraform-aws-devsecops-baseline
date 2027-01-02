variable "aws_region" {
  description = "AWS region used by every aliased account provider."
  type        = string
  default     = "us-east-1"

  validation {
    condition     = can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]$", var.aws_region))
    error_message = "aws_region must be a valid AWS region identifier."
  }
}

variable "deploy_role_name" {
  description = "Name of the deployment IAM role in each account that the aliased providers assume."
  type        = string
  default     = "terraform-deployer"

  validation {
    condition     = can(regex("^[A-Za-z0-9+=,.@_-]{1,64}$", var.deploy_role_name))
    error_message = "deploy_role_name must be 1-64 valid IAM role name characters."
  }
}

variable "dev_account_id" {
  description = "AWS account ID of the development account."
  type        = string
  default     = "111111111111"

  validation {
    condition     = can(regex("^[0-9]{12}$", var.dev_account_id))
    error_message = "dev_account_id must be a 12-digit AWS account ID."
  }
}

variable "staging_account_id" {
  description = "AWS account ID of the staging account."
  type        = string
  default     = "222222222222"

  validation {
    condition     = can(regex("^[0-9]{12}$", var.staging_account_id))
    error_message = "staging_account_id must be a 12-digit AWS account ID."
  }
}

variable "prod_account_id" {
  description = "AWS account ID of the production account."
  type        = string
  default     = "333333333333"

  validation {
    condition     = can(regex("^[0-9]{12}$", var.prod_account_id))
    error_message = "prod_account_id must be a 12-digit AWS account ID."
  }
}

variable "github_repository" {
  description = "Single GitHub repository ('owner/repo') whose workflows may assume the deploy roles in every account. Wildcards are forbidden."
  type        = string
  default     = "example-org/example-infrastructure"

  validation {
    condition = (
      can(regex("^[A-Za-z0-9](?:[A-Za-z0-9-]{0,37}[A-Za-z0-9])?/[A-Za-z0-9._-]{1,100}$", var.github_repository))
      && !strcontains(var.github_repository, "..")
      && !contains([".", ".."], split("/", var.github_repository)[1])
    )
    error_message = "github_repository must be a single repository in exact 'owner/repo' format without wildcards or path traversal."
  }
}

variable "prod_permissions_boundary_arn" {
  description = "Optional IAM permissions boundary policy ARN attached to both production deploy roles. When null, a customer-managed 'terraform-deploy-boundary' policy in the production account is used."
  type        = string
  default     = null

  validation {
    condition     = var.prod_permissions_boundary_arn == null ? true : can(regex("^arn:aws[a-z-]*:iam::[0-9]{12}:policy/.+$", var.prod_permissions_boundary_arn))
    error_message = "prod_permissions_boundary_arn must be null or a valid customer-managed IAM policy ARN."
  }
}

variable "tags" {
  description = "Common tags applied to the GitHub OIDC deploy resources in every account."
  type        = map(string)
  default = {
    ManagedBy = "opentofu"
    Baseline  = "devsecops"
  }

  validation {
    condition     = alltrue([for k, v in var.tags : length(k) >= 1 && length(k) <= 128 && length(v) <= 256])
    error_message = "Tag keys must be 1-128 characters and tag values must be at most 256 characters."
  }
}
