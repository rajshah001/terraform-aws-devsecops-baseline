output "patch_baseline_id" {
  description = "ID of the SSM patch baseline."
  value       = aws_ssm_patch_baseline.this.id
}

output "patch_baseline_arn" {
  description = "ARN of the SSM patch baseline."
  value       = aws_ssm_patch_baseline.this.arn
}

output "patch_group_id" {
  description = "ID of the SSM patch group registration, or null if register_patch_group is false."
  value       = try(aws_ssm_patch_group.this[0].id, null)
}

output "maintenance_window_id" {
  description = "ID of the SSM maintenance window."
  value       = aws_ssm_maintenance_window.this.id
}

output "maintenance_window_target_id" {
  description = "ID of the SSM maintenance window target."
  value       = aws_ssm_maintenance_window_target.this.id
}

output "maintenance_window_task_id" {
  description = "ID of the SSM maintenance window task running AWS-RunPatchBaseline."
  value       = aws_ssm_maintenance_window_task.this.id
}

output "service_role_arn" {
  description = "ARN of the least-privilege IAM service role assumed by the SSM maintenance window."
  value       = aws_iam_role.ssm_maintenance.arn
}
