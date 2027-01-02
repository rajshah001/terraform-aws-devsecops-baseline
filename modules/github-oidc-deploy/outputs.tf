output "oidc_provider_arn" {
  description = "ARN of the GitHub Actions IAM OIDC identity provider."
  value       = local.oidc_provider_arn
}

output "plan_role_arn" {
  description = "ARN of the read-only IAM role assumed from protected branch pushes."
  value       = aws_iam_role.plan.arn
}

output "plan_role_name" {
  description = "Name of the read-only IAM role assumed from protected branch pushes."
  value       = aws_iam_role.plan.name
}

output "apply_role_arn" {
  description = "ARN of the IAM role assumed only by the GitHub Environment."
  value       = aws_iam_role.apply.arn
}

output "apply_role_name" {
  description = "Name of the IAM role assumed only by the GitHub Environment."
  value       = aws_iam_role.apply.name
}

output "plan_allowed_subjects" {
  description = "Exact GitHub OIDC 'sub' claims permitted to assume the plan role."
  value       = local.subjects_by_role["plan"]
}

output "apply_allowed_subjects" {
  description = "Exact GitHub OIDC 'sub' claims permitted to assume the apply role."
  value       = local.subjects_by_role["apply"]
}
