output "dev" {
  description = "GitHub OIDC deploy role ARNs in the development account."
  value = {
    oidc_provider_arn = module.dev_deploy.oidc_provider_arn
    plan_role_arn     = module.dev_deploy.plan_role_arn
    apply_role_arn    = module.dev_deploy.apply_role_arn
  }
}

output "staging" {
  description = "GitHub OIDC deploy role ARNs in the staging account."
  value = {
    oidc_provider_arn = module.staging_deploy.oidc_provider_arn
    plan_role_arn     = module.staging_deploy.plan_role_arn
    apply_role_arn    = module.staging_deploy.apply_role_arn
  }
}

output "prod" {
  description = "GitHub OIDC deploy role ARNs in the production account."
  value = {
    oidc_provider_arn = module.prod_deploy.oidc_provider_arn
    plan_role_arn     = module.prod_deploy.plan_role_arn
    apply_role_arn    = module.prod_deploy.apply_role_arn
  }
}
