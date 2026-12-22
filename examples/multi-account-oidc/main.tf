# GitHub Actions --OIDC--> GitHub Actions role (deploy account)
#   --sts:AssumeRole--> hop role (deploy account)
#   --sts:AssumeRole with ExternalId--> target role (target account)

locals {
  target_partition = split(":", var.target_role_arn)[1]
  hop_role_name    = "${var.name_prefix}-github-hop"
}

module "github_actions_oidc" {
  source = "../../modules/github-actions-oidc"

  name_prefix                = var.name_prefix
  github_repository          = var.github_repository
  allowed_sub_suffixes       = var.allowed_sub_suffixes
  create_oidc_provider       = var.create_oidc_provider
  existing_oidc_provider_arn = var.existing_oidc_provider_arn
  tags                       = var.tags
}

resource "aws_iam_role" "hop" {
  name = local.hop_role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowGitHubActionsRole"
        Effect    = "Allow"
        Action    = "sts:AssumeRole"
        Principal = { AWS = [module.github_actions_oidc.role_arn] }
      }
    ]
  })

  tags = var.tags
}

resource "aws_iam_role_policy" "hop" {
  name = "${local.hop_role_name}-assume-target"
  role = aws_iam_role.hop.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "AllowAssumeTargetRole"
        Effect   = "Allow"
        Action   = "sts:AssumeRole"
        Resource = var.target_role_arn
      }
    ]
  })
}

resource "aws_iam_role" "target" {
  provider = aws.target

  # Created at exactly the ARN the hop role is allowed to assume.
  name = basename(var.target_role_arn)

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowDeployAccountHopRole"
        Effect    = "Allow"
        Action    = "sts:AssumeRole"
        Principal = { AWS = [aws_iam_role.hop.arn] }
        Condition = { StringEquals = { "sts:ExternalId" = var.external_id } }
      }
    ]
  })

  tags = var.tags

  lifecycle {
    precondition {
      condition     = split(":", var.target_role_arn)[4] == var.target_account_id
      error_message = "target_role_arn must belong to target_account_id, the account this configuration creates the role in."
    }
  }
}

resource "aws_iam_role_policy_attachment" "target" {
  for_each = var.target_policy_arns

  provider = aws.target

  role       = aws_iam_role.target.name
  policy_arn = each.value
}
