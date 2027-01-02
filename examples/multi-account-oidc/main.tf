# One GitHub OIDC deploy stack per AWS account. All three trust the same
# single repository, but each account owns its OIDC provider and roles, so a
# workflow can only reach the account whose role it names.

module "dev_deploy" {
  source = "../../modules/github-oidc-deploy"

  providers = {
    aws = aws.dev
  }

  name_prefix       = "acme-dev"
  github_repository = var.github_repository
  apply_environment = "dev"

  plan_managed_policy_arns  = ["arn:aws:iam::${var.dev_account_id}:policy/terraform-plan-readonly"]
  apply_managed_policy_arns = ["arn:aws:iam::${var.dev_account_id}:policy/terraform-apply-dev"]

  tags = var.tags
}

module "staging_deploy" {
  source = "../../modules/github-oidc-deploy"

  providers = {
    aws = aws.staging
  }

  name_prefix       = "acme-staging"
  github_repository = var.github_repository
  apply_environment = "staging"

  plan_managed_policy_arns  = ["arn:aws:iam::${var.staging_account_id}:policy/terraform-plan-readonly"]
  apply_managed_policy_arns = ["arn:aws:iam::${var.staging_account_id}:policy/terraform-apply-staging"]

  tags = var.tags
}

# Production gates the apply role behind the 'production' GitHub Environment
# and caps both roles with a permissions boundary.
module "prod_deploy" {
  source = "../../modules/github-oidc-deploy"

  providers = {
    aws = aws.prod
  }

  name_prefix              = "acme-prod"
  github_repository        = var.github_repository
  apply_environment        = "production"
  permissions_boundary_arn = coalesce(var.prod_permissions_boundary_arn, "arn:aws:iam::${var.prod_account_id}:policy/terraform-deploy-boundary")

  plan_managed_policy_arns  = ["arn:aws:iam::${var.prod_account_id}:policy/terraform-plan-readonly"]
  apply_managed_policy_arns = ["arn:aws:iam::${var.prod_account_id}:policy/terraform-apply-prod"]

  tags = var.tags
}
