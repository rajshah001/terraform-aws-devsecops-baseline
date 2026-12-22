mock_provider "aws" {}

# Policy invariants are asserted on the config-set `statement` blocks of each
# policy document. The computed `json` documents and ARNs below are replaced
# with realistic values only so the mock plan passes the provider's plan-time
# validation; resources wiring them together are still produced by the module.
override_data {
  target = data.aws_caller_identity.current
  values = {
    account_id = "123456789012"
  }
}

override_data {
  target = data.aws_partition.current
  values = {
    partition = "aws"
  }
}

override_data {
  target = data.aws_region.current
  values = {
    name = "us-east-1"
  }
}

override_data {
  target = data.aws_iam_policy_document.config_assume_role
  values = {
    json = "{}"
  }
}

override_data {
  target = data.aws_iam_policy_document.config_delivery
  values = {
    json = "{}"
  }
}

override_data {
  target = data.aws_iam_policy_document.kms_key[0]
  values = {
    json = "{}"
  }
}

override_data {
  target = data.aws_iam_policy_document.config_bucket
  values = {
    json = "{}"
  }
}

override_resource {
  target = aws_kms_key.config[0]
  values = {
    arn = "arn:aws:kms:us-east-1:123456789012:key/12345678-1234-1234-1234-123456789012"
  }
}

override_resource {
  target = aws_iam_role.config
  values = {
    arn = "arn:aws:iam::123456789012:role/devsecops-baseline-aws-config-us-east-1"
  }
}

run "default_plan" {
  command = plan

  assert {
    condition = (
      aws_iam_role.config.name == "devsecops-baseline-aws-config-us-east-1"
      && aws_iam_role.config.tags["Name"] == "devsecops-baseline-aws-config-us-east-1"
      && aws_iam_role_policy_attachment.config_service_role.role == aws_iam_role.config.name
      && aws_iam_role_policy_attachment.config_service_role.policy_arn == "arn:aws:iam::aws:policy/service-role/AWS_ConfigRole"
      && aws_iam_role_policy.config_delivery.name == "devsecops-baseline-aws-config-delivery"
      && aws_iam_role_policy.config_delivery.role == aws_iam_role.config.id
    )
    error_message = "The AWS Config IAM role must be named after name_prefix and carry the AWS_ConfigRole managed policy plus the module's inline delivery policy."
  }

  assert {
    condition = (
      length(aws_kms_key.config) == 1
      && aws_kms_key.config[0].enable_key_rotation
      && aws_kms_key.config[0].deletion_window_in_days == 30
      && aws_kms_key.config[0].tags["Name"] == "devsecops-baseline-aws-config-kms"
      && length(aws_kms_alias.config) == 1
      && aws_kms_alias.config[0].name == "alias/devsecops-baseline-aws-config-us-east-1"
      && aws_kms_alias.config[0].target_key_id == aws_kms_key.config[0].key_id
    )
    error_message = "By default the module must create one rotating, module-managed KMS key with an alias named after name_prefix."
  }

  assert {
    condition = (
      aws_s3_bucket.config.bucket == "devsecops-baseline-aws-config-123456789012-us-east-1"
      && !aws_s3_bucket.config.force_destroy
      && aws_s3_bucket.config.tags["Name"] == "devsecops-baseline-aws-config-123456789012-us-east-1"
      && one(aws_s3_bucket_ownership_controls.config.rule).object_ownership == "BucketOwnerEnforced"
      && aws_s3_bucket_public_access_block.config.block_public_acls
      && aws_s3_bucket_public_access_block.config.block_public_policy
      && aws_s3_bucket_public_access_block.config.ignore_public_acls
      && aws_s3_bucket_public_access_block.config.restrict_public_buckets
      && one(aws_s3_bucket_versioning.config.versioning_configuration).status == "Enabled"
    )
    error_message = "The AWS Config bucket must block public access, enforce bucket-owner enforcement, and enable versioning, and must not be force-destroyable."
  }

  assert {
    condition = (
      one(aws_s3_bucket_server_side_encryption_configuration.config.rule).bucket_key_enabled
      && one(one(aws_s3_bucket_server_side_encryption_configuration.config.rule).apply_server_side_encryption_by_default).sse_algorithm == "aws:kms"
      && one(one(aws_s3_bucket_server_side_encryption_configuration.config.rule).apply_server_side_encryption_by_default).kms_master_key_id == aws_kms_key.config[0].arn
      && aws_config_delivery_channel.this.s3_kms_key_arn == aws_kms_key.config[0].arn
    )
    error_message = "The AWS Config bucket must default to KMS encryption with bucket keys, using the same key the delivery channel is told to use."
  }

  assert {
    condition = (
      aws_s3_bucket_lifecycle_configuration.config.rule[0].id == "expire-config-history"
      && aws_s3_bucket_lifecycle_configuration.config.rule[0].status == "Enabled"
      && aws_s3_bucket_lifecycle_configuration.config.rule[0].expiration[0].days == 365
      && aws_s3_bucket_lifecycle_configuration.config.rule[0].noncurrent_version_expiration[0].noncurrent_days == 365
      && aws_s3_bucket_lifecycle_configuration.config.rule[0].abort_incomplete_multipart_upload[0].days_after_initiation == 7
      && aws_s3_bucket_policy.config.bucket == aws_s3_bucket.config.id
    )
    error_message = "The AWS Config bucket must expire delivered objects and noncurrent versions after the retention period."
  }

  assert {
    condition = (
      aws_config_configuration_recorder.this.name == "default"
      && aws_config_configuration_recorder.this.role_arn == aws_iam_role.config.arn
      && one(aws_config_configuration_recorder.this.recording_group).all_supported
      && one(aws_config_configuration_recorder.this.recording_group).include_global_resource_types
      && one(aws_config_configuration_recorder.this.recording_mode).recording_frequency == "CONTINUOUS"
      && aws_config_delivery_channel.this.name == "default"
      && aws_config_delivery_channel.this.s3_bucket_name == aws_s3_bucket.config.id
      && aws_config_delivery_channel.this.s3_key_prefix == null
      && one(aws_config_delivery_channel.this.snapshot_delivery_properties).delivery_frequency == "TwentyFour_Hours"
      && aws_config_configuration_recorder_status.this.name == "default"
      && aws_config_configuration_recorder_status.this.is_enabled
    )
    error_message = "By default the module must deliver to the module's bucket from an enabled recorder named default."
  }

  assert {
    condition = (
      output.recorder_name == "default"
      && output.delivery_channel_name == "default"
      && output.s3_bucket_id == aws_s3_bucket.config.id
      && output.s3_bucket_arn == aws_s3_bucket.config.arn
      && output.kms_key_arn == aws_kms_key.config[0].arn
      && output.iam_role_arn == aws_iam_role.config.arn
    )
    error_message = "The module outputs must expose the recorder, delivery channel, bucket, KMS key, and IAM role it created."
  }
}

run "policy_invariants" {
  command = plan

  assert {
    condition = alltrue([
      for statement in concat(
        data.aws_iam_policy_document.config_assume_role.statement,
        data.aws_iam_policy_document.config_delivery.statement,
        data.aws_iam_policy_document.kms_key[0].statement,
        data.aws_iam_policy_document.config_bucket.statement,
        ) : statement.effect != "Allow" || alltrue([
          for principal in statement.principals : principal.type != "*" && alltrue([
            for identifier in principal.identifiers : !strcontains(identifier, "*") && !strcontains(identifier, "$${")
          ])
      ])
    ])
    error_message = "No IAM trust, KMS key, or bucket policy may grant access to a wildcard or unvalidated principal."
  }

  assert {
    condition = (
      length(data.aws_iam_policy_document.config_assume_role.statement) == 1
      && toset(data.aws_iam_policy_document.config_assume_role.statement[0].actions) == toset(["sts:AssumeRole"])
      && [for principal in data.aws_iam_policy_document.config_assume_role.statement[0].principals : principal.type] == ["Service"]
      && toset(flatten([for principal in data.aws_iam_policy_document.config_assume_role.statement[0].principals : principal.identifiers])) == toset(["config.amazonaws.com"])
      && toset(flatten([for c in data.aws_iam_policy_document.config_assume_role.statement[0].condition : c.values if c.test == "StringEquals" && c.variable == "aws:SourceAccount"])) == toset(["123456789012"])
    )
    error_message = "The AWS Config IAM role must be assumable only by the AWS Config service principal of the current account."
  }

  assert {
    condition = (
      [for statement in data.aws_iam_policy_document.kms_key[0].statement : statement.sid] == ["EnableRootAccountPermissions", "AllowConfigServiceEncryption", "AllowConfigRoleEncryption"]
      && toset(data.aws_iam_policy_document.kms_key[0].statement[0].actions) == toset(["kms:*"])
      && [for principal in data.aws_iam_policy_document.kms_key[0].statement[0].principals : principal.type] == ["AWS"]
      && toset(flatten([for principal in data.aws_iam_policy_document.kms_key[0].statement[0].principals : principal.identifiers])) == toset(["arn:aws:iam::123456789012:root"])
    )
    error_message = "Only the account root may administer the AWS Config KMS key."
  }

  assert {
    condition = (
      toset(data.aws_iam_policy_document.kms_key[0].statement[1].actions) == toset(["kms:Decrypt", "kms:DescribeKey", "kms:GenerateDataKey", "kms:GenerateDataKeyWithoutPlaintext"])
      && [for principal in data.aws_iam_policy_document.kms_key[0].statement[1].principals : principal.type] == ["Service"]
      && toset(flatten([for principal in data.aws_iam_policy_document.kms_key[0].statement[1].principals : principal.identifiers])) == toset(["config.amazonaws.com"])
      && toset(flatten([for c in data.aws_iam_policy_document.kms_key[0].statement[1].condition : c.values if c.test == "StringEquals" && c.variable == "aws:SourceAccount"])) == toset(["123456789012"])
      && toset(flatten([for c in data.aws_iam_policy_document.kms_key[0].statement[1].condition : c.values if c.test == "ArnLike" && c.variable == "aws:SourceArn"])) == toset(["arn:aws:config:us-east-1:123456789012:*"])
    )
    error_message = "The AWS Config service must only use the KMS key for this account, as pinned by aws:SourceAccount and aws:SourceArn."
  }

  assert {
    condition = (
      toset(data.aws_iam_policy_document.kms_key[0].statement[2].actions) == toset(["kms:Decrypt", "kms:DescribeKey", "kms:GenerateDataKey", "kms:GenerateDataKeyWithoutPlaintext"])
      && [for principal in data.aws_iam_policy_document.kms_key[0].statement[2].principals : principal.type] == ["AWS"]
      && toset(flatten([for principal in data.aws_iam_policy_document.kms_key[0].statement[2].principals : principal.identifiers])) == toset([aws_iam_role.config.arn])
    )
    error_message = "Only the module's own AWS Config IAM role may use the KMS key alongside the account root and the Config service."
  }

  assert {
    condition = (
      [for statement in data.aws_iam_policy_document.config_delivery.statement : statement.sid] == ["AllowConfigS3BucketRead", "AllowConfigS3ObjectPut", "AllowConfigKMSDelivery"]
      && alltrue([for statement in data.aws_iam_policy_document.config_delivery.statement : length(statement.principals) == 0])
      && toset(data.aws_iam_policy_document.config_delivery.statement[0].actions) == toset(["s3:GetBucketAcl", "s3:ListBucket"])
      && toset(data.aws_iam_policy_document.config_delivery.statement[0].resources) == toset([aws_s3_bucket.config.arn])
      && toset(data.aws_iam_policy_document.config_delivery.statement[1].actions) == toset(["s3:PutObject"])
      && toset(data.aws_iam_policy_document.config_delivery.statement[1].resources) == toset(["${aws_s3_bucket.config.arn}/AWSLogs/123456789012/Config/*"])
      && toset(flatten([for c in data.aws_iam_policy_document.config_delivery.statement[1].condition : c.values if c.test == "StringEquals" && c.variable == "s3:x-amz-acl"])) == toset(["bucket-owner-full-control"])
      && toset(data.aws_iam_policy_document.config_delivery.statement[2].actions) == toset(["kms:Decrypt", "kms:DescribeKey", "kms:GenerateDataKey", "kms:GenerateDataKeyWithoutPlaintext"])
      && toset(data.aws_iam_policy_document.config_delivery.statement[2].resources) == toset([aws_kms_key.config[0].arn])
    )
    error_message = "The AWS Config IAM role may only read the module's bucket, write owner-controlled objects under its AWSLogs prefix, and use the module's KMS key."
  }

  assert {
    condition = (
      [for statement in data.aws_iam_policy_document.config_bucket.statement : statement.sid] == ["DenyInsecureTransport", "AWSConfigBucketPermissionsCheck", "AWSConfigBucketDelivery"]
      && data.aws_iam_policy_document.config_bucket.statement[0].effect == "Deny"
      && toset(data.aws_iam_policy_document.config_bucket.statement[0].actions) == toset(["s3:*"])
      && [for principal in data.aws_iam_policy_document.config_bucket.statement[0].principals : principal.type] == ["*"]
      && toset(flatten([for principal in data.aws_iam_policy_document.config_bucket.statement[0].principals : principal.identifiers])) == toset(["*"])
      && toset(flatten([for c in data.aws_iam_policy_document.config_bucket.statement[0].condition : c.values if c.test == "Bool" && c.variable == "aws:SecureTransport"])) == toset(["false"])
    )
    error_message = "The bucket policy's only wildcard principal must be the Deny of insecure transport."
  }

  assert {
    condition = (
      alltrue([
        for statement in [
          data.aws_iam_policy_document.config_bucket.statement[1],
          data.aws_iam_policy_document.config_bucket.statement[2],
          ] : statement.effect == "Allow" && alltrue([
            for principal in statement.principals : principal.type == "Service" && toset(principal.identifiers) == toset(["config.amazonaws.com"])
        ]) && toset(flatten([for c in statement.condition : c.values if c.test == "StringEquals" && c.variable == "aws:SourceAccount"])) == toset(["123456789012"])
      ])
      && toset(data.aws_iam_policy_document.config_bucket.statement[1].actions) == toset(["s3:GetBucketAcl", "s3:ListBucket"])
      && toset(data.aws_iam_policy_document.config_bucket.statement[1].resources) == toset([aws_s3_bucket.config.arn])
      && toset(data.aws_iam_policy_document.config_bucket.statement[2].actions) == toset(["s3:PutObject"])
      && toset(data.aws_iam_policy_document.config_bucket.statement[2].resources) == toset(["${aws_s3_bucket.config.arn}/AWSLogs/123456789012/Config/*"])
      && toset(flatten([for c in data.aws_iam_policy_document.config_bucket.statement[2].condition : c.values if c.test == "StringEquals" && c.variable == "s3:x-amz-acl"])) == toset(["bucket-owner-full-control"])
    )
    error_message = "The bucket policy must grant the AWS Config service of this account read access to the bucket and owner-controlled delivery under its AWSLogs prefix only."
  }
}

run "name_prefix" {
  command = plan

  variables {
    name_prefix = "acme-prod"
  }

  assert {
    condition = (
      aws_iam_role.config.name == "acme-prod-aws-config-us-east-1"
      && aws_iam_role_policy.config_delivery.name == "acme-prod-aws-config-delivery"
      && aws_kms_key.config[0].tags["Name"] == "acme-prod-aws-config-kms"
      && aws_kms_alias.config[0].name == "alias/acme-prod-aws-config-us-east-1"
      && aws_s3_bucket.config.bucket == "acme-prod-aws-config-123456789012-us-east-1"
      && output.s3_bucket_id == aws_s3_bucket.config.id
    )
    error_message = "name_prefix must prefix the IAM role, inline policy, KMS key, alias, and default bucket names."
  }
}

run "bucket_name" {
  command = plan

  variables {
    bucket_name = "acme-prod-aws-config-logs"
  }

  assert {
    condition = (
      aws_s3_bucket.config.bucket == "acme-prod-aws-config-logs"
      && aws_s3_bucket.config.tags["Name"] == "acme-prod-aws-config-logs"
      && aws_config_delivery_channel.this.s3_bucket_name == aws_s3_bucket.config.id
      && output.s3_bucket_id == aws_s3_bucket.config.id
    )
    error_message = "bucket_name must replace the generated bucket name everywhere the bucket is referenced."
  }
}

run "bucket_force_destroy" {
  command = plan

  variables {
    bucket_force_destroy = true
  }

  assert {
    condition     = aws_s3_bucket.config.force_destroy
    error_message = "bucket_force_destroy must be passed through to the AWS Config bucket."
  }
}

run "s3_key_prefix" {
  command = plan

  variables {
    s3_key_prefix = "/config-logs/"
  }

  assert {
    condition = (
      aws_config_delivery_channel.this.s3_key_prefix == "config-logs"
      && toset(data.aws_iam_policy_document.config_delivery.statement[1].resources) == toset(["${aws_s3_bucket.config.arn}/config-logs/AWSLogs/123456789012/Config/*"])
      && toset(data.aws_iam_policy_document.config_bucket.statement[2].resources) == toset(["${aws_s3_bucket.config.arn}/config-logs/AWSLogs/123456789012/Config/*"])
    )
    error_message = "s3_key_prefix must be trimmed of slashes and applied to the delivery channel, the IAM delivery policy, and the bucket policy alike."
  }
}

run "log_retention_days" {
  command = plan

  variables {
    log_retention_days = 730
  }

  assert {
    condition = (
      aws_s3_bucket_lifecycle_configuration.config.rule[0].expiration[0].days == 730
      && aws_s3_bucket_lifecycle_configuration.config.rule[0].noncurrent_version_expiration[0].noncurrent_days == 730
    )
    error_message = "log_retention_days must expire both current and noncurrent AWS Config objects after that many days."
  }
}

run "kms_key_arn" {
  command = plan

  variables {
    kms_key_arn = "arn:aws:kms:us-east-1:123456789012:key/12345678-1234-1234-1234-123456789012"
  }

  assert {
    condition = (
      length(aws_kms_key.config) == 0
      && length(aws_kms_alias.config) == 0
      && length(data.aws_iam_policy_document.kms_key) == 0
      && output.kms_key_arn == var.kms_key_arn
      && aws_config_delivery_channel.this.s3_kms_key_arn == var.kms_key_arn
      && one(one(aws_s3_bucket_server_side_encryption_configuration.config.rule).apply_server_side_encryption_by_default).kms_master_key_id == var.kms_key_arn
      && toset(data.aws_iam_policy_document.config_delivery.statement[2].resources) == toset([var.kms_key_arn])
    )
    error_message = "kms_key_arn must make the bucket, delivery channel, and IAM delivery policy use the existing key instead of creating a module-managed one."
  }
}

run "kms_deletion_window_in_days" {
  command = plan

  variables {
    kms_deletion_window_in_days = 7
  }

  assert {
    condition     = aws_kms_key.config[0].deletion_window_in_days == 7
    error_message = "kms_deletion_window_in_days must set the deletion window of the module-managed KMS key."
  }
}

run "recorder_name" {
  command = plan

  variables {
    recorder_name = "org-baseline"
  }

  assert {
    condition = (
      aws_config_configuration_recorder.this.name == "org-baseline"
      && aws_config_configuration_recorder_status.this.name == "org-baseline"
      && output.recorder_name == "org-baseline"
    )
    error_message = "recorder_name must name the configuration recorder, its status, and the recorder_name output."
  }
}

run "delivery_channel_name" {
  command = plan

  variables {
    delivery_channel_name = "org-baseline"
  }

  assert {
    condition = (
      aws_config_delivery_channel.this.name == "org-baseline"
      && output.delivery_channel_name == "org-baseline"
    )
    error_message = "delivery_channel_name must name the delivery channel and the delivery_channel_name output."
  }
}

run "include_global_resource_types" {
  command = plan

  variables {
    include_global_resource_types = false
  }

  assert {
    condition     = !one(aws_config_configuration_recorder.this.recording_group).include_global_resource_types
    error_message = "include_global_resource_types must control whether the recorder records global (IAM) resource types."
  }
}

run "recording_frequency" {
  command = plan

  variables {
    recording_frequency = "DAILY"
  }

  assert {
    condition     = one(aws_config_configuration_recorder.this.recording_mode).recording_frequency == "DAILY"
    error_message = "recording_frequency must set the recording frequency of the configuration recorder."
  }
}

run "delivery_frequency" {
  command = plan

  variables {
    delivery_frequency = "Twelve_Hours"
  }

  assert {
    condition     = one(aws_config_delivery_channel.this.snapshot_delivery_properties).delivery_frequency == "Twelve_Hours"
    error_message = "delivery_frequency must set the config snapshot delivery frequency of the delivery channel."
  }
}

run "is_recording_enabled" {
  command = plan

  variables {
    is_recording_enabled = false
  }

  assert {
    condition     = !aws_config_configuration_recorder_status.this.is_enabled
    error_message = "is_recording_enabled must control whether the configuration recorder is recording."
  }
}

run "tags" {
  command = plan

  variables {
    tags = { Environment = "production", Owner = "platform" }
  }

  assert {
    condition = (
      aws_iam_role.config.tags == tomap({ Name = "devsecops-baseline-aws-config-us-east-1", Environment = "production", Owner = "platform" })
      && aws_kms_key.config[0].tags == tomap({ Name = "devsecops-baseline-aws-config-kms", Environment = "production", Owner = "platform" })
      && aws_s3_bucket.config.tags == tomap({ Name = "devsecops-baseline-aws-config-123456789012-us-east-1", Environment = "production", Owner = "platform" })
    )
    error_message = "tags must be merged onto the IAM role, KMS key, and bucket without overriding the module's own Name tags."
  }
}

run "rejects_malformed_bucket_name" {
  command = plan

  variables {
    bucket_name = "Invalid_Bucket_Name"
  }

  expect_failures = [var.bucket_name]
}

run "rejects_non_kms_key_arn" {
  command = plan

  variables {
    kms_key_arn = "arn:aws:s3:::acme-aws-config"
  }

  expect_failures = [var.kms_key_arn]
}

run "rejects_retention_below_thirty_days" {
  command = plan

  variables {
    log_retention_days = 7
  }

  expect_failures = [var.log_retention_days]
}
