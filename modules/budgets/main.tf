data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

locals {
  account_id  = data.aws_caller_identity.current.account_id
  partition   = data.aws_partition.current.partition
  budget_name = "${var.name_prefix}-monthly"
  topic_name  = "${var.name_prefix}-budget-alerts"

  # The budget action's IAM definition addresses identities by name, not ARN.
  action_target = var.action_target_arn == null ? null : regex("^arn:aws[a-z-]*:iam::[0-9]{12}:(role|user|group)/([A-Za-z0-9+=,.@_-]+)$", var.action_target_arn)
}

# ------------------------------------------------------------------------------
# SNS Topic for Budget Notifications
# ------------------------------------------------------------------------------

# No customer-managed key: AWS Budgets can only publish to an encrypted topic when the key
# policy also grants it access, and budget notifications carry no secrets.
# trivy:ignore:AWS-0095
resource "aws_sns_topic" "budget_alerts" {
  name = local.topic_name

  tags = merge(var.tags, {
    Name = local.topic_name
  })
}

data "aws_iam_policy_document" "budget_alerts" {
  statement {
    sid       = "AllowBudgetsToPublish"
    effect    = "Allow"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.budget_alerts.arn]

    principals {
      type        = "Service"
      identifiers = ["budgets.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.account_id]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = ["arn:${local.partition}:budgets::${local.account_id}:*"]
    }
  }
}

resource "aws_sns_topic_policy" "budget_alerts" {
  arn    = aws_sns_topic.budget_alerts.arn
  policy = data.aws_iam_policy_document.budget_alerts.json
}

resource "aws_sns_topic_subscription" "email" {
  for_each = var.alert_emails

  topic_arn = aws_sns_topic.budget_alerts.arn
  protocol  = "email"
  endpoint  = each.value
}

# ------------------------------------------------------------------------------
# Monthly Cost Budget with Warning and Critical Notifications
# ------------------------------------------------------------------------------

resource "aws_budgets_budget" "monthly" {
  name         = local.budget_name
  budget_type  = "COST"
  time_unit    = "MONTHLY"
  limit_amount = tostring(var.monthly_limit)
  limit_unit   = var.currency

  notification {
    comparison_operator = "GREATER_THAN"
    notification_type   = "ACTUAL"
    threshold           = var.warning_threshold
    threshold_type      = "PERCENTAGE"

    subscriber_sns_topic_arns = [aws_sns_topic.budget_alerts.arn]
  }

  notification {
    comparison_operator = "GREATER_THAN"
    notification_type   = "ACTUAL"
    threshold           = 100
    threshold_type      = "PERCENTAGE"

    subscriber_sns_topic_arns = [aws_sns_topic.budget_alerts.arn]
  }

  tags = merge(var.tags, {
    Name = local.budget_name
  })

  lifecycle {
    precondition {
      condition     = !var.enable_actions || (var.action_target_arn != null && var.action_execution_role_arn != null)
      error_message = "action_target_arn and action_execution_role_arn are required when enable_actions is true."
    }
  }

  # AWS Budgets rejects an SNS subscriber whose topic policy does not yet allow it to publish.
  depends_on = [aws_sns_topic_policy.budget_alerts]
}

# ------------------------------------------------------------------------------
# Opt-in Budget Action: Attach a Deny-All IAM Policy at 100% of the Budget
# ------------------------------------------------------------------------------

data "aws_iam_policy_document" "deny_all" {
  statement {
    sid       = "DenyAll"
    effect    = "Deny"
    actions   = ["*"]
    resources = ["*"]
  }
}

resource "aws_iam_policy" "deny_all" {
  count = var.enable_actions ? 1 : 0

  name        = "${var.name_prefix}-budget-deny-all"
  description = "Deny-all policy attached to the budget action target when monthly spend reaches 100%"

  policy = data.aws_iam_policy_document.deny_all.json

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-budget-deny-all"
  })
}

resource "aws_budgets_budget_action" "deny_all" {
  count = var.enable_actions ? 1 : 0

  budget_name        = aws_budgets_budget.monthly.name
  notification_type  = "ACTUAL"
  action_type        = "APPLY_IAM_POLICY"
  approval_model     = "AUTOMATIC"
  execution_role_arn = var.action_execution_role_arn

  action_threshold {
    action_threshold_type  = "PERCENTAGE"
    action_threshold_value = 100
  }

  definition {
    iam_action_definition {
      policy_arn = aws_iam_policy.deny_all[0].arn
      roles      = local.action_target[0] == "role" ? [local.action_target[1]] : null
      users      = local.action_target[0] == "user" ? [local.action_target[1]] : null
      groups     = local.action_target[0] == "group" ? [local.action_target[1]] : null
    }
  }

  subscriber {
    address           = aws_sns_topic.budget_alerts.arn
    subscription_type = "SNS"
  }
}
