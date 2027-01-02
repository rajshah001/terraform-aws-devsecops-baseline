data "aws_partition" "current" {}

locals {
  oidc_provider_arn = var.create_oidc_provider ? aws_iam_openid_connect_provider.github[0].arn : var.existing_oidc_provider_arn

  # Exact sub claims per role. The apply role deliberately has no branch subject:
  # a branch push is not environment gated, so only a job referencing the GitHub
  # Environment may obtain write credentials.
  subjects_by_role = {
    plan  = sort([for branch in var.plan_branches : "repo:${var.github_repository}:ref:refs/heads/${branch}"])
    apply = ["repo:${var.github_repository}:environment:${var.apply_environment}"]
  }

  # Built with jsonencode instead of aws_iam_policy_document so the emitted trust
  # policy stays assertable under the mock providers used by `tofu test`.
  trust_policy_by_role = {
    for role, subjects in local.subjects_by_role : role => jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Sid       = "GitHubOidc${title(role)}Trust"
          Effect    = "Allow"
          Action    = "sts:AssumeRoleWithWebIdentity"
          Principal = { Federated = [local.oidc_provider_arn] }
          Condition = {
            StringEquals = {
              "token.actions.githubusercontent.com:aud" = ["sts.amazonaws.com"]
              "token.actions.githubusercontent.com:sub" = subjects
            }
          }
        },
      ]
    })
  }

  plan_policy_arns = length(var.plan_managed_policy_arns) > 0 ? var.plan_managed_policy_arns : toset(["arn:${data.aws_partition.current.partition}:iam::aws:policy/ReadOnlyAccess"])
}

# ------------------------------------------------------------------------------
# GitHub Actions OIDC Identity Provider
# ------------------------------------------------------------------------------

resource "aws_iam_openid_connect_provider" "github" {
  count = var.create_oidc_provider ? 1 : 0

  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = var.thumbprint_list

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-github-oidc"
  })
}

# ------------------------------------------------------------------------------
# Read-Only Plan Role (trusted from protected branch pushes)
# ------------------------------------------------------------------------------

resource "aws_iam_role" "plan" {
  name                 = "${var.name_prefix}-github-oidc-plan"
  description          = "Read-only IAM role assumed via GitHub Actions OIDC from protected branches of ${var.github_repository}"
  assume_role_policy   = local.trust_policy_by_role["plan"]
  max_session_duration = var.max_session_duration
  permissions_boundary = var.permissions_boundary_arn

  tags = merge(var.tags, {
    Name             = "${var.name_prefix}-github-oidc-plan"
    GitHubRepository = var.github_repository
    DeployAccess     = "plan"
  })

  lifecycle {
    precondition {
      condition     = var.create_oidc_provider || var.existing_oidc_provider_arn != null
      error_message = "existing_oidc_provider_arn must be provided when create_oidc_provider is false."
    }
  }
}

resource "aws_iam_role_policy_attachment" "plan" {
  for_each = local.plan_policy_arns

  role       = aws_iam_role.plan.name
  policy_arn = each.value
}

# ------------------------------------------------------------------------------
# Environment-Gated Apply Role (trusted only from the GitHub Environment)
# ------------------------------------------------------------------------------

resource "aws_iam_role" "apply" {
  name                 = "${var.name_prefix}-github-oidc-apply"
  description          = "IAM role assumed via GitHub Actions OIDC by the '${var.apply_environment}' environment of ${var.github_repository}"
  assume_role_policy   = local.trust_policy_by_role["apply"]
  max_session_duration = var.max_session_duration
  permissions_boundary = var.permissions_boundary_arn

  tags = merge(var.tags, {
    Name              = "${var.name_prefix}-github-oidc-apply"
    GitHubRepository  = var.github_repository
    GitHubEnvironment = var.apply_environment
    DeployAccess      = "apply"
  })

  lifecycle {
    precondition {
      condition     = var.create_oidc_provider || var.existing_oidc_provider_arn != null
      error_message = "existing_oidc_provider_arn must be provided when create_oidc_provider is false."
    }
  }
}

resource "aws_iam_role_policy_attachment" "apply" {
  for_each = var.apply_managed_policy_arns

  role       = aws_iam_role.apply.name
  policy_arn = each.value
}
