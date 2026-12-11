data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

data "aws_region" "current" {}

locals {
  account_id            = data.aws_caller_identity.current.account_id
  partition             = data.aws_partition.current.partition
  region                = data.aws_region.current.name
  create_vpc_flow_logs  = var.enable_vpc_flow_logs && length(var.vpc_ids) > 0
  create_flow_logs_kms  = local.create_vpc_flow_logs && var.flow_logs_kms_key_arn == null
  flow_logs_kms_key_arn = local.create_flow_logs_kms ? aws_kms_key.vpc_flow_logs[0].arn : var.flow_logs_kms_key_arn
}

# ------------------------------------------------------------------------------
# Account-Level S3 Block Public Access
# ------------------------------------------------------------------------------

resource "aws_s3_account_public_access_block" "this" {
  count = var.enable_s3_account_public_access_block ? 1 : 0

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# ------------------------------------------------------------------------------
# Regional EBS Encryption by Default
# ------------------------------------------------------------------------------

resource "aws_ebs_encryption_by_default" "this" {
  count = var.enable_ebs_encryption_by_default ? 1 : 0

  enabled = true
}

resource "aws_ebs_default_kms_key" "this" {
  count = var.enable_ebs_encryption_by_default && var.ebs_default_kms_key_arn != null ? 1 : 0

  key_arn = var.ebs_default_kms_key_arn

  depends_on = [aws_ebs_encryption_by_default.this]
}

# ------------------------------------------------------------------------------
# VPC Flow Logs into a KMS-Encrypted CloudWatch Log Group
# ------------------------------------------------------------------------------

data "aws_iam_policy_document" "flow_logs_kms_key" {
  count = local.create_flow_logs_kms ? 1 : 0

  statement {
    sid       = "EnableRootAccountPermissions"
    effect    = "Allow"
    actions   = ["kms:*"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:${local.partition}:iam::${local.account_id}:root"]
    }
  }

  statement {
    sid    = "AllowCloudWatchLogsEncryption"
    effect = "Allow"
    actions = [
      "kms:Decrypt*",
      "kms:Describe*",
      "kms:Encrypt*",
      "kms:GenerateDataKey*",
      "kms:ReEncrypt*",
    ]
    resources = ["*"]

    principals {
      type        = "Service"
      identifiers = ["logs.${local.region}.amazonaws.com"]
    }

    condition {
      test     = "ArnEquals"
      variable = "kms:EncryptionContext:aws:logs:arn"
      values   = ["arn:${local.partition}:logs:${local.region}:${local.account_id}:log-group:${var.flow_log_group_name}"]
    }
  }
}

resource "aws_kms_key" "vpc_flow_logs" {
  count = local.create_flow_logs_kms ? 1 : 0

  description             = "Customer-managed KMS key for VPC Flow Logs CloudWatch Log Group"
  deletion_window_in_days = var.kms_deletion_window_in_days
  enable_key_rotation     = true
  policy                  = data.aws_iam_policy_document.flow_logs_kms_key[0].json

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-vpc-flow-logs-kms"
  })
}

resource "aws_kms_alias" "vpc_flow_logs" {
  count = local.create_flow_logs_kms ? 1 : 0

  name          = "alias/${var.name_prefix}-vpc-flow-logs-${local.region}"
  target_key_id = aws_kms_key.vpc_flow_logs[0].key_id
}

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  count = local.create_vpc_flow_logs ? 1 : 0

  name              = var.flow_log_group_name
  retention_in_days = var.flow_log_retention_days
  kms_key_id        = local.flow_logs_kms_key_arn

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-vpc-flow-logs"
  })
}

data "aws_iam_policy_document" "vpc_flow_logs_assume_role" {
  count = local.create_vpc_flow_logs ? 1 : 0

  statement {
    sid     = "AllowVPCFlowLogsAssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.account_id]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = ["arn:${local.partition}:ec2:${local.region}:${local.account_id}:*"]
    }
  }
}

resource "aws_iam_role" "vpc_flow_logs" {
  count = local.create_vpc_flow_logs ? 1 : 0

  name               = "${var.name_prefix}-vpc-flow-logs-${local.region}"
  assume_role_policy = data.aws_iam_policy_document.vpc_flow_logs_assume_role[0].json

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-vpc-flow-logs-${local.region}"
  })
}

data "aws_iam_policy_document" "vpc_flow_logs_delivery" {
  count = local.create_vpc_flow_logs ? 1 : 0

  statement {
    sid    = "AllowCloudWatchLogStreamDelivery"
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams",
      "logs:PutLogEvents",
    ]
    resources = [
      aws_cloudwatch_log_group.vpc_flow_logs[0].arn,
      "${aws_cloudwatch_log_group.vpc_flow_logs[0].arn}:*",
    ]
  }
}

resource "aws_iam_role_policy" "vpc_flow_logs" {
  count = local.create_vpc_flow_logs ? 1 : 0

  name   = "${var.name_prefix}-vpc-flow-logs-delivery"
  role   = aws_iam_role.vpc_flow_logs[0].id
  policy = data.aws_iam_policy_document.vpc_flow_logs_delivery[0].json
}

resource "aws_flow_log" "this" {
  for_each = local.create_vpc_flow_logs ? toset(var.vpc_ids) : toset([])

  vpc_id                   = each.value
  traffic_type             = var.flow_log_traffic_type
  log_destination_type     = "cloud-watch-logs"
  log_destination          = aws_cloudwatch_log_group.vpc_flow_logs[0].arn
  iam_role_arn             = aws_iam_role.vpc_flow_logs[0].arn
  max_aggregation_interval = var.flow_log_max_aggregation_interval

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-vpc-flow-log-${each.value}"
  })

  depends_on = [aws_iam_role_policy.vpc_flow_logs]
}

# ------------------------------------------------------------------------------
# Opt-in AWS GuardDuty Detector
# ------------------------------------------------------------------------------

resource "aws_guardduty_detector" "this" {
  count = var.enable_guardduty ? 1 : 0

  enable                       = true
  finding_publishing_frequency = var.guardduty_finding_publishing_frequency

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-guardduty-${local.region}"
  })
}

# ------------------------------------------------------------------------------
# Opt-in AWS Security Hub (AWS Foundational Security Best Practices only)
# ------------------------------------------------------------------------------

resource "aws_securityhub_account" "this" {
  count = var.enable_security_hub ? 1 : 0

  enable_default_standards  = false
  control_finding_generator = "SECURITY_CONTROL"
  auto_enable_controls      = true
}

resource "aws_securityhub_standards_subscription" "aws_foundational" {
  count = var.enable_security_hub ? 1 : 0

  standards_arn = "arn:${local.partition}:securityhub:${local.region}::standards/aws-foundational-security-best-practices/v/1.0.0"

  depends_on = [aws_securityhub_account.this]
}
