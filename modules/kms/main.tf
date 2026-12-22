data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  partition  = data.aws_partition.current.partition
}

# ------------------------------------------------------------------------------
# Customer-Managed KMS Key with Least-Privilege Key Policy
# ------------------------------------------------------------------------------

data "aws_iam_policy_document" "key" {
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

  dynamic "statement" {
    for_each = length(var.key_administrator_arns) > 0 ? [var.key_administrator_arns] : []

    content {
      sid    = "AllowKeyAdministrators"
      effect = "Allow"
      actions = [
        "kms:Create*",
        "kms:Delete*",
        "kms:Enable*",
        "kms:Disable*",
        "kms:Put*",
        "kms:Update*",
        "kms:TagResource",
        "kms:UntagResource",
        "kms:Describe*",
        "kms:List*",
      ]
      resources = ["*"]

      principals {
        type        = "AWS"
        identifiers = statement.value
      }

      condition {
        test     = "StringEquals"
        variable = "aws:PrincipalArn"
        values   = statement.value
      }
    }
  }

  dynamic "statement" {
    for_each = length(var.key_user_arns) > 0 ? [var.key_user_arns] : []

    content {
      sid    = "AllowKeyUsers"
      effect = "Allow"
      actions = [
        "kms:Decrypt",
        "kms:Encrypt",
        "kms:ReEncrypt*",
        "kms:GenerateDataKey*",
        "kms:DescribeKey",
      ]
      resources = ["*"]

      principals {
        type        = "AWS"
        identifiers = statement.value
      }

      condition {
        test     = "StringEquals"
        variable = "aws:PrincipalArn"
        values   = statement.value
      }

      dynamic "condition" {
        for_each = length(var.allowed_via_services) > 0 ? [var.allowed_via_services] : []

        content {
          test     = "StringEquals"
          variable = "aws:ViaService"
          values   = condition.value
        }
      }
    }
  }
}

resource "aws_kms_key" "this" {
  description             = "Customer-managed KMS key for ${var.name_prefix}-${var.alias_suffix}"
  deletion_window_in_days = var.deletion_window_in_days
  enable_key_rotation     = true
  is_enabled              = var.is_enabled
  rotation_period_in_days = var.rotation_period_in_days
  policy                  = data.aws_iam_policy_document.key.json

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-${var.alias_suffix}"
  })
}

resource "aws_kms_alias" "this" {
  name          = "alias/${var.name_prefix}-${var.alias_suffix}"
  target_key_id = aws_kms_key.this.key_id
}
