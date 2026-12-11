output "oidc_provider_arn" {
  description = "ARN of the GitHub Actions IAM OIDC identity provider."
  value       = local.oidc_provider_arn
}

output "role_arn" {
  description = "ARN of the repository-scoped IAM role for GitHub Actions OIDC."
  value       = aws_iam_role.github_actions.arn
}

output "role_name" {
  description = "Name of the repository-scoped IAM role for GitHub Actions OIDC."
  value       = aws_iam_role.github_actions.name
}

output "allowed_subjects" {
  description = "List of GitHub OIDC 'sub' claim values permitted to assume the IAM role."
  value       = local.allowed_subjects
}
