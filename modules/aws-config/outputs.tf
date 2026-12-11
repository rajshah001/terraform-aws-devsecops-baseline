output "recorder_name" {
  description = "Name of the AWS Config configuration recorder."
  value       = aws_config_configuration_recorder.this.name
}

output "delivery_channel_name" {
  description = "Name of the AWS Config delivery channel."
  value       = aws_config_delivery_channel.this.name
}

output "s3_bucket_id" {
  description = "ID (name) of the S3 bucket receiving AWS Config deliveries."
  value       = aws_s3_bucket.config.id
}

output "s3_bucket_arn" {
  description = "ARN of the S3 bucket receiving AWS Config deliveries."
  value       = aws_s3_bucket.config.arn
}

output "kms_key_arn" {
  description = "ARN of the KMS key encrypting AWS Config S3 deliveries."
  value       = local.kms_key_arn
}

output "iam_role_arn" {
  description = "ARN of the IAM role assumed by the AWS Config recorder."
  value       = aws_iam_role.config.arn
}
