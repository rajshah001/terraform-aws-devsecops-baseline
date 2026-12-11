data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

data "aws_region" "current" {}

locals {
  account_id          = data.aws_caller_identity.current.account_id
  partition           = data.aws_partition.current.partition
  region              = data.aws_region.current.name
  patch_baseline_name = coalesce(var.patch_baseline_name, "${var.name_prefix}-patch-baseline")
}

# ------------------------------------------------------------------------------
# SSM Patch Baseline & Patch Group Registration
# ------------------------------------------------------------------------------

resource "aws_ssm_patch_baseline" "this" {
  name                              = local.patch_baseline_name
  description                       = var.patch_baseline_description
  operating_system                  = var.operating_system
  approved_patches_compliance_level = var.compliance_level

  approval_rule {
    approve_after_days  = var.approve_after_days
    compliance_level    = var.compliance_level
    enable_non_security = var.enable_non_security

    dynamic "patch_filter" {
      for_each = var.patch_filters
      content {
        key    = patch_filter.value.key
        values = patch_filter.value.values
      }
    }
  }

  tags = merge(var.tags, {
    Name = local.patch_baseline_name
  })
}

resource "aws_ssm_patch_group" "this" {
  count = var.register_patch_group ? 1 : 0

  baseline_id = aws_ssm_patch_baseline.this.id
  patch_group = var.patch_group
}

# ------------------------------------------------------------------------------
# Least-Privilege IAM Service Role for SSM Maintenance Window
# ------------------------------------------------------------------------------

data "aws_iam_policy_document" "ssm_maintenance_assume_role" {
  statement {
    sid     = "AllowSSMMaintenanceWindowAssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ssm.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.account_id]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = ["arn:${local.partition}:ssm:${local.region}:${local.account_id}:*"]
    }
  }
}

resource "aws_iam_role" "ssm_maintenance" {
  name               = "${var.name_prefix}-ssm-maintenance-${local.region}"
  assume_role_policy = data.aws_iam_policy_document.ssm_maintenance_assume_role.json

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-ssm-maintenance-${local.region}"
  })
}

data "aws_iam_policy_document" "ssm_maintenance" {
  statement {
    sid       = "AllowRunPatchBaselineDocument"
    effect    = "Allow"
    actions   = ["ssm:SendCommand"]
    resources = ["arn:${local.partition}:ssm:${local.region}::document/AWS-RunPatchBaseline"]
  }

  statement {
    sid    = "AllowSendCommandOnTaggedInstancesOnly"
    effect = "Allow"
    actions = [
      "ssm:CancelCommand",
      "ssm:SendCommand",
    ]
    resources = ["arn:${local.partition}:ec2:${local.region}:${local.account_id}:instance/*"]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/${var.target_tag_key}"
      values   = var.target_tag_values
    }
  }

  statement {
    sid    = "AllowReadPatchCommandStatus"
    effect = "Allow"
    actions = [
      "ssm:GetCommandInvocation",
      "ssm:ListCommandInvocations",
      "ssm:ListCommands",
    ]
    resources = ["arn:${local.partition}:ssm:${local.region}:${local.account_id}:*"]
  }

  statement {
    sid    = "AllowResolveInstanceTagTargets"
    effect = "Allow"
    actions = [
      "ec2:DescribeInstanceStatus",
      "ec2:DescribeInstances",
      "ssm:DescribeInstanceInformation",
      "tag:GetResources",
    ]
    # EC2 Describe* and tag:GetResources do not support resource-level ARN scoping in AWS IAM;
    # all write/command actions above are strictly scoped to AWS-RunPatchBaseline and tagged instances.
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "ssm_maintenance" {
  name   = "${var.name_prefix}-ssm-maintenance-least-privilege"
  role   = aws_iam_role.ssm_maintenance.id
  policy = data.aws_iam_policy_document.ssm_maintenance.json
}

# ------------------------------------------------------------------------------
# SSM Maintenance Window, Tag Target, and AWS-RunPatchBaseline Task
# ------------------------------------------------------------------------------

resource "aws_ssm_maintenance_window" "this" {
  name                       = "${var.name_prefix}-patch-window"
  description                = "Maintenance window for automated SSM patching"
  schedule                   = var.schedule
  schedule_timezone          = var.schedule_timezone
  duration                   = var.window_duration_hours
  cutoff                     = var.window_cutoff_hours
  allow_unassociated_targets = false
  enabled                    = var.maintenance_window_enabled

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-patch-window"
  })

  lifecycle {
    precondition {
      condition     = var.window_cutoff_hours < var.window_duration_hours
      error_message = "window_cutoff_hours must be strictly less than window_duration_hours."
    }
  }
}

resource "aws_ssm_maintenance_window_target" "this" {
  window_id     = aws_ssm_maintenance_window.this.id
  name          = "${var.name_prefix}-patch-targets"
  description   = "EC2 instances selected by tag for automated patching"
  resource_type = "INSTANCE"

  targets {
    key    = "tag:${var.target_tag_key}"
    values = var.target_tag_values
  }
}

resource "aws_ssm_maintenance_window_task" "this" {
  window_id        = aws_ssm_maintenance_window.this.id
  name             = "${var.name_prefix}-run-patch-baseline"
  description      = "Run AWS-RunPatchBaseline on tagged EC2 instances"
  task_type        = "RUN_COMMAND"
  task_arn         = "AWS-RunPatchBaseline"
  priority         = var.task_priority
  service_role_arn = aws_iam_role.ssm_maintenance.arn
  max_concurrency  = var.max_concurrency
  max_errors       = var.max_errors

  targets {
    key    = "WindowTargetIds"
    values = [aws_ssm_maintenance_window_target.this.id]
  }

  task_invocation_parameters {
    run_command_parameters {
      comment         = "Automated patching via AWS-RunPatchBaseline"
      timeout_seconds = var.command_timeout_seconds

      parameter {
        name   = "Operation"
        values = [var.patch_operation]
      }

      parameter {
        name   = "RebootOption"
        values = [var.reboot_option]
      }
    }
  }

  depends_on = [aws_iam_role_policy.ssm_maintenance]
}
