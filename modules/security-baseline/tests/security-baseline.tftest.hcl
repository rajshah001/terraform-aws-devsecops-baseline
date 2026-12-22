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
  target = data.aws_iam_policy_document.flow_logs_kms_key[0]
  values = {
    json = "{}"
  }
}

override_data {
  target = data.aws_iam_policy_document.vpc_flow_logs_assume_role[0]
  values = {
    json = "{}"
  }
}

override_data {
  target = data.aws_iam_policy_document.vpc_flow_logs_delivery[0]
  values = {
    json = "{}"
  }
}

override_resource {
  target = aws_cloudwatch_log_group.vpc_flow_logs[0]
  values = {
    arn = "arn:aws:logs:us-east-1:123456789012:log-group:/aws/vpc/flow-logs"
  }
}

override_resource {
  target = aws_iam_role.vpc_flow_logs[0]
  values = {
    arn = "arn:aws:iam::123456789012:role/devsecops-baseline-vpc-flow-logs-us-east-1"
  }
}

run "default_plan" {
  command = plan

  assert {
    condition = (
      length(aws_s3_account_public_access_block.this) == 1
      && aws_s3_account_public_access_block.this[0].block_public_acls
      && aws_s3_account_public_access_block.this[0].block_public_policy
      && aws_s3_account_public_access_block.this[0].ignore_public_acls
      && aws_s3_account_public_access_block.this[0].restrict_public_buckets
      && output.s3_account_public_access_block_id == aws_s3_account_public_access_block.this[0].id
    )
    error_message = "By default the module must block all four forms of S3 public access at the account level."
  }

  assert {
    condition = (
      length(aws_ebs_encryption_by_default.this) == 1
      && aws_ebs_encryption_by_default.this[0].enabled
      && output.ebs_encryption_by_default_enabled
      && length(aws_ebs_default_kms_key.this) == 0
    )
    error_message = "By default the module must enable EBS encryption by default and leave the default key as the AWS managed aws/ebs key."
  }

  assert {
    condition = (
      length(aws_flow_log.this) == 0
      && length(aws_cloudwatch_log_group.vpc_flow_logs) == 0
      && length(aws_iam_role.vpc_flow_logs) == 0
      && length(aws_iam_role_policy.vpc_flow_logs) == 0
      && length(aws_kms_key.vpc_flow_logs) == 0
      && length(aws_kms_alias.vpc_flow_logs) == 0
      && output.flow_log_group_arn == null
      && output.flow_log_kms_key_arn == null
      && output.flow_log_iam_role_arn == null
      && length(output.flow_log_ids) == 0
    )
    error_message = "With no vpc_ids the module must create no flow log resources and expose null flow log outputs."
  }

  assert {
    condition = (
      length(aws_guardduty_detector.this) == 0
      && length(aws_securityhub_account.this) == 0
      && length(aws_securityhub_standards_subscription.aws_foundational) == 0
      && output.guardduty_detector_id == null
      && output.security_hub_arn == null
      && output.security_hub_fsbp_subscription_id == null
    )
    error_message = "GuardDuty and Security Hub incur ongoing charges and must stay opt-in: no detector or hub resources by default."
  }
}

run "vpc_flow_logs_policy_invariants" {
  command = plan

  variables {
    vpc_ids = ["vpc-0123456789abcdef0", "vpc-0123456789abcdef1"]
  }

  assert {
    condition = alltrue([
      for statement in concat(data.aws_iam_policy_document.flow_logs_kms_key[0].statement, data.aws_iam_policy_document.vpc_flow_logs_assume_role[0].statement) : alltrue([
        for principal in statement.principals : principal.type != "*" && alltrue([
          for identifier in principal.identifiers : !strcontains(identifier, "*") && !strcontains(identifier, "$${")
        ])
      ])
    ])
    error_message = "The flow logs KMS key policy and IAM trust policy must never carry a wildcard or unvalidated principal."
  }

  assert {
    condition = (
      [for statement in data.aws_iam_policy_document.flow_logs_kms_key[0].statement : statement.sid] == ["EnableRootAccountPermissions", "AllowCloudWatchLogsEncryption"]
      && [for principal in one([for statement in data.aws_iam_policy_document.flow_logs_kms_key[0].statement : statement if statement.sid == "EnableRootAccountPermissions"]).principals : principal.type] == ["AWS"]
      && toset(flatten([for principal in one([for statement in data.aws_iam_policy_document.flow_logs_kms_key[0].statement : statement if statement.sid == "EnableRootAccountPermissions"]).principals : principal.identifiers])) == toset(["arn:aws:iam::123456789012:root"])
      && [for principal in one([for statement in data.aws_iam_policy_document.flow_logs_kms_key[0].statement : statement if statement.sid == "AllowCloudWatchLogsEncryption"]).principals : principal.type] == ["Service"]
      && toset(flatten([for principal in one([for statement in data.aws_iam_policy_document.flow_logs_kms_key[0].statement : statement if statement.sid == "AllowCloudWatchLogsEncryption"]).principals : principal.identifiers])) == toset(["logs.us-east-1.amazonaws.com"])
    )
    error_message = "The flow logs KMS key policy must trust only the account root and the CloudWatch Logs service principal of the current region."
  }

  assert {
    condition = (
      toset(one([for statement in data.aws_iam_policy_document.flow_logs_kms_key[0].statement : statement if statement.sid == "AllowCloudWatchLogsEncryption"]).actions) == toset(["kms:Decrypt*", "kms:Describe*", "kms:Encrypt*", "kms:GenerateDataKey*", "kms:ReEncrypt*"])
      && toset(flatten([for c in one([for statement in data.aws_iam_policy_document.flow_logs_kms_key[0].statement : statement if statement.sid == "AllowCloudWatchLogsEncryption"]).condition : c.values if c.test == "ArnEquals" && c.variable == "kms:EncryptionContext:aws:logs:arn"])) == toset(["arn:aws:logs:us-east-1:123456789012:log-group:/aws/vpc/flow-logs"])
    )
    error_message = "The flow logs KMS key policy must scope the CloudWatch Logs principal to the module's own log group through the encryption context."
  }

  assert {
    condition = (
      length(data.aws_iam_policy_document.vpc_flow_logs_assume_role[0].statement) == 1
      && toset(data.aws_iam_policy_document.vpc_flow_logs_assume_role[0].statement[0].actions) == toset(["sts:AssumeRole"])
      && [for principal in data.aws_iam_policy_document.vpc_flow_logs_assume_role[0].statement[0].principals : principal.type] == ["Service"]
      && toset(flatten([for principal in data.aws_iam_policy_document.vpc_flow_logs_assume_role[0].statement[0].principals : principal.identifiers])) == toset(["vpc-flow-logs.amazonaws.com"])
    )
    error_message = "The flow logs IAM role must be assumable only by the VPC Flow Logs service principal."
  }

  assert {
    condition = (
      toset(flatten([for c in data.aws_iam_policy_document.vpc_flow_logs_assume_role[0].statement[0].condition : c.values if c.test == "StringEquals" && c.variable == "aws:SourceAccount"])) == toset(["123456789012"])
      && toset(flatten([for c in data.aws_iam_policy_document.vpc_flow_logs_assume_role[0].statement[0].condition : c.values if c.test == "ArnLike" && c.variable == "aws:SourceArn"])) == toset(["arn:aws:ec2:us-east-1:123456789012:*"])
    )
    error_message = "The flow logs IAM trust policy must pin the service to the current account with aws:SourceAccount and aws:SourceArn conditions."
  }

  assert {
    condition = (
      length(data.aws_iam_policy_document.vpc_flow_logs_delivery[0].statement) == 1
      && toset(data.aws_iam_policy_document.vpc_flow_logs_delivery[0].statement[0].actions) == toset(["logs:CreateLogStream", "logs:DescribeLogGroups", "logs:DescribeLogStreams", "logs:PutLogEvents"])
      && toset(data.aws_iam_policy_document.vpc_flow_logs_delivery[0].statement[0].resources) == toset(["arn:aws:logs:us-east-1:123456789012:log-group:/aws/vpc/flow-logs", "arn:aws:logs:us-east-1:123456789012:log-group:/aws/vpc/flow-logs:*"])
      && length(data.aws_iam_policy_document.vpc_flow_logs_delivery[0].statement[0].principals) == 0
    )
    error_message = "The flow logs IAM role must only be allowed to write to the module's own log group."
  }

  assert {
    condition = (
      length(aws_cloudwatch_log_group.vpc_flow_logs) == 1
      && aws_cloudwatch_log_group.vpc_flow_logs[0].name == "/aws/vpc/flow-logs"
      && aws_cloudwatch_log_group.vpc_flow_logs[0].retention_in_days == 365
      && aws_cloudwatch_log_group.vpc_flow_logs[0].kms_key_id == aws_kms_key.vpc_flow_logs[0].arn
      && length(aws_kms_key.vpc_flow_logs) == 1
      && aws_kms_key.vpc_flow_logs[0].enable_key_rotation
      && aws_kms_key.vpc_flow_logs[0].policy == data.aws_iam_policy_document.flow_logs_kms_key[0].json
      && length(aws_kms_alias.vpc_flow_logs) == 1
      && aws_kms_alias.vpc_flow_logs[0].name == "alias/devsecops-baseline-vpc-flow-logs-us-east-1"
      && aws_kms_alias.vpc_flow_logs[0].target_key_id == aws_kms_key.vpc_flow_logs[0].key_id
    )
    error_message = "VPC Flow Logs must land in a log group encrypted by a rotating, module-managed KMS key."
  }

  # data.aws_iam_policy_document.vpc_flow_logs_delivery reads the log group ARN,
  # so its json is only known after apply; its statements are asserted above.
  assert {
    condition = (
      aws_iam_role.vpc_flow_logs[0].name == "devsecops-baseline-vpc-flow-logs-us-east-1"
      && aws_iam_role.vpc_flow_logs[0].assume_role_policy == data.aws_iam_policy_document.vpc_flow_logs_assume_role[0].json
      && aws_iam_role_policy.vpc_flow_logs[0].name == "devsecops-baseline-vpc-flow-logs-delivery"
      && aws_iam_role_policy.vpc_flow_logs[0].role == aws_iam_role.vpc_flow_logs[0].id
    )
    error_message = "The flow logs IAM role and its inline delivery policy must be named after name_prefix, and the role must carry the module's own trust policy."
  }

  assert {
    condition = (
      length(aws_flow_log.this) == 2
      && alltrue([
        for vpc_id, flow_log in aws_flow_log.this :
        flow_log.vpc_id == vpc_id
        && flow_log.traffic_type == "ALL"
        && flow_log.log_destination_type == "cloud-watch-logs"
        && flow_log.log_destination == "arn:aws:logs:us-east-1:123456789012:log-group:/aws/vpc/flow-logs"
        && flow_log.iam_role_arn == "arn:aws:iam::123456789012:role/devsecops-baseline-vpc-flow-logs-us-east-1"
        && flow_log.max_aggregation_interval == 600
        && flow_log.tags["Name"] == "devsecops-baseline-vpc-flow-log-${vpc_id}"
      ])
    )
    error_message = "Every VPC in vpc_ids must get one flow log capturing all traffic into the module's encrypted log group through the module's IAM role."
  }

  assert {
    condition = (
      keys(output.flow_log_ids) == ["vpc-0123456789abcdef0", "vpc-0123456789abcdef1"]
      && output.flow_log_ids["vpc-0123456789abcdef1"] == aws_flow_log.this["vpc-0123456789abcdef1"].id
      && output.flow_log_group_arn == "arn:aws:logs:us-east-1:123456789012:log-group:/aws/vpc/flow-logs"
      && output.flow_log_kms_key_arn == aws_kms_key.vpc_flow_logs[0].arn
      && output.flow_log_iam_role_arn == "arn:aws:iam::123456789012:role/devsecops-baseline-vpc-flow-logs-us-east-1"
    )
    error_message = "The flow log outputs must expose the module's log group, KMS key, IAM role, and one flow log ID per VPC."
  }
}

run "name_prefix" {
  command = plan

  variables {
    name_prefix      = "acme-prod"
    vpc_ids          = ["vpc-0123456789abcdef0"]
    enable_guardduty = true
  }

  assert {
    condition = (
      aws_kms_key.vpc_flow_logs[0].tags["Name"] == "acme-prod-vpc-flow-logs-kms"
      && aws_kms_alias.vpc_flow_logs[0].name == "alias/acme-prod-vpc-flow-logs-us-east-1"
      && aws_cloudwatch_log_group.vpc_flow_logs[0].tags["Name"] == "acme-prod-vpc-flow-logs"
      && aws_iam_role.vpc_flow_logs[0].name == "acme-prod-vpc-flow-logs-us-east-1"
      && aws_iam_role_policy.vpc_flow_logs[0].name == "acme-prod-vpc-flow-logs-delivery"
      && aws_flow_log.this["vpc-0123456789abcdef0"].tags["Name"] == "acme-prod-vpc-flow-log-vpc-0123456789abcdef0"
      && aws_guardduty_detector.this[0].tags["Name"] == "acme-prod-guardduty-us-east-1"
    )
    error_message = "name_prefix must prefix the flow logs KMS key, alias, log group, IAM role, inline policy, flow log, and GuardDuty detector names."
  }
}

run "enable_s3_account_public_access_block" {
  command = plan

  variables {
    enable_s3_account_public_access_block = false
  }

  assert {
    condition = (
      length(aws_s3_account_public_access_block.this) == 0
      && output.s3_account_public_access_block_id == null
    )
    error_message = "enable_s3_account_public_access_block = false must remove the account-level S3 public access block."
  }
}

run "enable_ebs_encryption_by_default" {
  command = plan

  variables {
    enable_ebs_encryption_by_default = false
  }

  assert {
    condition = (
      length(aws_ebs_encryption_by_default.this) == 0
      && length(aws_ebs_default_kms_key.this) == 0
      && !output.ebs_encryption_by_default_enabled
    )
    error_message = "enable_ebs_encryption_by_default = false must leave regional EBS encryption untouched and report it as disabled."
  }
}

run "ebs_default_kms_key_arn" {
  command = plan

  variables {
    ebs_default_kms_key_arn = "arn:aws:kms:us-east-1:123456789012:key/12345678-1234-1234-1234-123456789012"
  }

  assert {
    condition = (
      length(aws_ebs_default_kms_key.this) == 1
      && aws_ebs_default_kms_key.this[0].key_arn == var.ebs_default_kms_key_arn
      && length(aws_ebs_encryption_by_default.this) == 1
    )
    error_message = "ebs_default_kms_key_arn must set the regional default EBS encryption key on top of enabling EBS encryption."
  }
}

run "enable_vpc_flow_logs" {
  command = plan

  variables {
    enable_vpc_flow_logs = false
    vpc_ids              = ["vpc-0123456789abcdef0"]
  }

  assert {
    condition = (
      length(aws_flow_log.this) == 0
      && length(aws_cloudwatch_log_group.vpc_flow_logs) == 0
      && length(aws_iam_role.vpc_flow_logs) == 0
      && length(aws_iam_role_policy.vpc_flow_logs) == 0
      && length(aws_kms_key.vpc_flow_logs) == 0
      && output.flow_log_group_arn == null
      && length(output.flow_log_ids) == 0
    )
    error_message = "enable_vpc_flow_logs = false must create no flow log, log group, IAM role, or KMS key even when vpc_ids is set."
  }
}

run "vpc_ids" {
  command = plan

  variables {
    vpc_ids = ["vpc-11111111111111111", "vpc-22222222222222222"]
  }

  assert {
    condition = (
      keys(aws_flow_log.this) == ["vpc-11111111111111111", "vpc-22222222222222222"]
      && alltrue([for vpc_id, flow_log in aws_flow_log.this : flow_log.vpc_id == vpc_id])
      && keys(output.flow_log_ids) == ["vpc-11111111111111111", "vpc-22222222222222222"]
    )
    error_message = "vpc_ids must create exactly one flow log per VPC, keyed by VPC ID."
  }
}

run "flow_log_group_name" {
  command = plan

  variables {
    vpc_ids             = ["vpc-0123456789abcdef0"]
    flow_log_group_name = "/acme/vpc/flow-logs"
  }

  assert {
    condition = (
      aws_cloudwatch_log_group.vpc_flow_logs[0].name == "/acme/vpc/flow-logs"
      && toset(flatten([for c in one([for statement in data.aws_iam_policy_document.flow_logs_kms_key[0].statement : statement if statement.sid == "AllowCloudWatchLogsEncryption"]).condition : c.values if c.variable == "kms:EncryptionContext:aws:logs:arn"])) == toset(["arn:aws:logs:us-east-1:123456789012:log-group:/acme/vpc/flow-logs"])
    )
    error_message = "flow_log_group_name must name the log group and be echoed into the KMS key policy's encryption context condition."
  }
}

run "flow_log_retention_days" {
  command = plan

  variables {
    vpc_ids                 = ["vpc-0123456789abcdef0"]
    flow_log_retention_days = 90
  }

  assert {
    condition     = aws_cloudwatch_log_group.vpc_flow_logs[0].retention_in_days == 90
    error_message = "flow_log_retention_days must set the retention of the flow logs log group."
  }
}

run "flow_log_traffic_type" {
  command = plan

  variables {
    vpc_ids               = ["vpc-0123456789abcdef0"]
    flow_log_traffic_type = "REJECT"
  }

  assert {
    condition     = alltrue([for flow_log in aws_flow_log.this : flow_log.traffic_type == "REJECT"])
    error_message = "flow_log_traffic_type must set the traffic type of every flow log."
  }
}

run "flow_log_max_aggregation_interval" {
  command = plan

  variables {
    vpc_ids                           = ["vpc-0123456789abcdef0"]
    flow_log_max_aggregation_interval = 60
  }

  assert {
    condition     = alltrue([for flow_log in aws_flow_log.this : flow_log.max_aggregation_interval == 60])
    error_message = "flow_log_max_aggregation_interval must set the aggregation interval of every flow log."
  }
}

run "flow_logs_kms_key_arn" {
  command = plan

  variables {
    vpc_ids               = ["vpc-0123456789abcdef0"]
    flow_logs_kms_key_arn = "arn:aws:kms:us-east-1:123456789012:key/12345678-1234-1234-1234-123456789012"
  }

  assert {
    condition = (
      length(aws_kms_key.vpc_flow_logs) == 0
      && length(aws_kms_alias.vpc_flow_logs) == 0
      && length(data.aws_iam_policy_document.flow_logs_kms_key) == 0
      && aws_cloudwatch_log_group.vpc_flow_logs[0].kms_key_id == var.flow_logs_kms_key_arn
      && output.flow_log_kms_key_arn == var.flow_logs_kms_key_arn
    )
    error_message = "flow_logs_kms_key_arn must make the log group use the existing key instead of creating a module-managed one."
  }
}

run "kms_deletion_window_in_days" {
  command = plan

  variables {
    vpc_ids                     = ["vpc-0123456789abcdef0"]
    kms_deletion_window_in_days = 7
  }

  assert {
    condition     = aws_kms_key.vpc_flow_logs[0].deletion_window_in_days == 7
    error_message = "kms_deletion_window_in_days must set the deletion window of the module-managed flow logs KMS key."
  }
}

run "enable_guardduty" {
  command = plan

  variables {
    enable_guardduty = true
  }

  assert {
    condition = (
      length(aws_guardduty_detector.this) == 1
      && aws_guardduty_detector.this[0].enable
      && aws_guardduty_detector.this[0].finding_publishing_frequency == "FIFTEEN_MINUTES"
      && aws_guardduty_detector.this[0].tags["Name"] == "devsecops-baseline-guardduty-us-east-1"
      && output.guardduty_detector_id == aws_guardduty_detector.this[0].id
      && length(aws_securityhub_account.this) == 0
    )
    error_message = "enable_guardduty = true must create one enabled detector in the current region without also enabling Security Hub."
  }
}

run "guardduty_finding_publishing_frequency" {
  command = plan

  variables {
    enable_guardduty                       = true
    guardduty_finding_publishing_frequency = "SIX_HOURS"
  }

  assert {
    condition     = aws_guardduty_detector.this[0].finding_publishing_frequency == "SIX_HOURS"
    error_message = "guardduty_finding_publishing_frequency must set the finding publishing frequency of the detector."
  }
}

run "enable_security_hub" {
  command = plan

  variables {
    enable_security_hub = true
  }

  assert {
    condition = (
      length(aws_securityhub_account.this) == 1
      && !aws_securityhub_account.this[0].enable_default_standards
      && aws_securityhub_account.this[0].control_finding_generator == "SECURITY_CONTROL"
      && aws_securityhub_account.this[0].auto_enable_controls
      && length(aws_securityhub_standards_subscription.aws_foundational) == 1
      && aws_securityhub_standards_subscription.aws_foundational[0].standards_arn == "arn:aws:securityhub:us-east-1::standards/aws-foundational-security-best-practices/v/1.0.0"
      && output.security_hub_arn == aws_securityhub_account.this[0].arn
      && output.security_hub_fsbp_subscription_id == aws_securityhub_standards_subscription.aws_foundational[0].id
      && length(aws_guardduty_detector.this) == 0
    )
    error_message = "enable_security_hub = true must enable Security Hub subscribed only to the AWS Foundational Security Best Practices standard, without also enabling GuardDuty."
  }
}

run "tags" {
  command = plan

  variables {
    vpc_ids          = ["vpc-0123456789abcdef0"]
    enable_guardduty = true
    tags             = { Environment = "production", Owner = "platform" }
  }

  assert {
    condition = (
      aws_kms_key.vpc_flow_logs[0].tags == tomap({ Name = "devsecops-baseline-vpc-flow-logs-kms", Environment = "production", Owner = "platform" })
      && aws_cloudwatch_log_group.vpc_flow_logs[0].tags == tomap({ Name = "devsecops-baseline-vpc-flow-logs", Environment = "production", Owner = "platform" })
      && aws_iam_role.vpc_flow_logs[0].tags == tomap({ Name = "devsecops-baseline-vpc-flow-logs-us-east-1", Environment = "production", Owner = "platform" })
      && aws_flow_log.this["vpc-0123456789abcdef0"].tags == tomap({ Name = "devsecops-baseline-vpc-flow-log-vpc-0123456789abcdef0", Environment = "production", Owner = "platform" })
      && aws_guardduty_detector.this[0].tags == tomap({ Name = "devsecops-baseline-guardduty-us-east-1", Environment = "production", Owner = "platform" })
    )
    error_message = "tags must be merged onto every taggable resource without overriding the module's own Name tags."
  }
}

run "rejects_malformed_vpc_ids" {
  command = plan

  variables {
    vpc_ids = ["vpc-0123456789abcdef0", "sg-0123456789abcdef0"]
  }

  expect_failures = [var.vpc_ids]
}

run "rejects_non_kms_flow_logs_key_arn" {
  command = plan

  variables {
    flow_logs_kms_key_arn = "arn:aws:s3:::acme-flow-logs"
  }

  expect_failures = [var.flow_logs_kms_key_arn]
}

run "rejects_kms_deletion_window_under_seven_days" {
  command = plan

  variables {
    kms_deletion_window_in_days = 1
  }

  expect_failures = [var.kms_deletion_window_in_days]
}
