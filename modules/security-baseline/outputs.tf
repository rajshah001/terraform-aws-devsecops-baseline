output "s3_account_public_access_block_id" {
  description = "ID of the account-level S3 public access block, or null if disabled."
  value       = try(aws_s3_account_public_access_block.this[0].id, null)
}

output "ebs_encryption_by_default_enabled" {
  description = "Whether regional EBS encryption by default is enabled."
  value       = try(aws_ebs_encryption_by_default.this[0].enabled, false)
}

output "flow_log_group_arn" {
  description = "ARN of the CloudWatch Log Group receiving VPC Flow Logs, or null if flow logs are not enabled."
  value       = try(aws_cloudwatch_log_group.vpc_flow_logs[0].arn, null)
}

output "flow_log_kms_key_arn" {
  description = "ARN of the KMS key encrypting the VPC Flow Logs CloudWatch Log Group, or null if flow logs are not enabled."
  value       = local.create_vpc_flow_logs ? local.flow_logs_kms_key_arn : null
}

output "flow_log_iam_role_arn" {
  description = "ARN of the IAM role used by VPC Flow Logs, or null if flow logs are not enabled."
  value       = try(aws_iam_role.vpc_flow_logs[0].arn, null)
}

output "flow_log_ids" {
  description = "Map of VPC ID to VPC Flow Log ID."
  value       = { for vpc_id, fl in aws_flow_log.this : vpc_id => fl.id }
}

output "guardduty_detector_id" {
  description = "ID of the GuardDuty detector, or null if GuardDuty is disabled."
  value       = try(aws_guardduty_detector.this[0].id, null)
}

output "security_hub_arn" {
  description = "ARN of the Security Hub account resource, or null if Security Hub is disabled."
  value       = try(aws_securityhub_account.this[0].arn, null)
}

output "security_hub_fsbp_subscription_id" {
  description = "ID of the AWS Foundational Security Best Practices Security Hub standard subscription, or null if disabled."
  value       = try(aws_securityhub_standards_subscription.aws_foundational[0].id, null)
}
