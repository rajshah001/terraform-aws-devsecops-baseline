output "aws_config" {
  description = "AWS Config baseline outputs."
  value       = module.devsecops_baseline.aws_config
}

output "security_baseline" {
  description = "Security baseline outputs."
  value       = module.devsecops_baseline.security_baseline
}

output "ssm_patching" {
  description = "SSM patching baseline outputs."
  value       = module.devsecops_baseline.ssm_patching
}

output "github_actions_oidc" {
  description = "GitHub Actions OIDC outputs."
  value       = module.devsecops_baseline.github_actions_oidc
}
