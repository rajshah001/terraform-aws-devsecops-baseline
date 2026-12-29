locals {
  oidc_url          = "https://token.actions.githubusercontent.com"
  oidc_provider_arn = var.create_oidc_provider ? aws_iam_openid_connect_provider.github[0].arn : var.existing_oidc_provider_arn
  role_name         = coalesce(var.role_name, "${var.name_prefix}-github-actions-oidc")

  # Every allowed subject is strictly prefixed with the validated single owner/repo.
  allowed_subjects = [
    for suffix in var.allowed_sub_suffixes : "repo:${var.github_repository}:${suffix}"
  ]

  has_wildcard_subject = anytrue([
    for subject in local.allowed_subjects : strcontains(subject, "*") || strcontains(subject, "?")
  ])
}

# ------------------------------------------------------------------------------
# GitHub Actions OIDC Identity Provider
# ------------------------------------------------------------------------------

resource "aws_iam_openid_connect_provider" "github" {
  count = var.create_oidc_provider ? 1 : 0

  url             = local.oidc_url
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = var.thumbprint_list

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-github-actions-oidc"
  })
}

# ------------------------------------------------------------------------------
# Repository-Scoped IAM Role for GitHub Actions OIDC
# ------------------------------------------------------------------------------

data "aws_iam_policy_document" "assume_role" {
  statement {
    sid     = "AllowGitHubActionsOIDCForSingleRepository"
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = local.has_wildcard_subject ? "StringLike" : "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = local.allowed_subjects
    }
  }
}

resource "aws_iam_role" "github_actions" {
  name                 = local.role_name
  description          = "IAM role assumed via OIDC by GitHub Actions workflows in ${var.github_repository}"
  assume_role_policy   = data.aws_iam_policy_document.assume_role.json
  max_session_duration = var.max_session_duration
  permissions_boundary = var.permissions_boundary_arn

  tags = merge(var.tags, {
    Name             = local.role_name
    GitHubRepository = var.github_repository
  })

  lifecycle {
    precondition {
      condition     = var.create_oidc_provider || var.existing_oidc_provider_arn != null
      error_message = "existing_oidc_provider_arn must be provided when create_oidc_provider is false."
    }

    precondition {
      condition     = var.allow_wildcard_subjects || !local.has_wildcard_subject
      error_message = "Wildcard subject suffixes (for example the repository-wide '*' or 'ref:refs/heads/*') require allow_wildcard_subjects = true. Keep the default posture of rejecting wildcard GitHub OIDC subjects; wildcards remain scoped to the single configured github_repository."
    }
  }
}

resource "aws_iam_role_policy_attachment" "managed" {
  for_each = var.managed_policy_arns

  role       = aws_iam_role.github_actions.name
  policy_arn = each.value
}
