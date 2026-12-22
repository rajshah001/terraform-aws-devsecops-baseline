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
  target = data.aws_iam_policy_document.ssm_maintenance_assume_role
  values = {
    json = "{}"
  }
}

override_data {
  target = data.aws_iam_policy_document.ssm_maintenance
  values = {
    json = "{}"
  }
}

override_resource {
  target = aws_iam_role.ssm_maintenance
  values = {
    arn = "arn:aws:iam::123456789012:role/devsecops-baseline-ssm-maintenance-us-east-1"
  }
}

run "default_plan" {
  command = plan

  assert {
    condition = (
      aws_ssm_patch_baseline.this.name == "devsecops-baseline-patch-baseline"
      && aws_ssm_patch_baseline.this.description == "DevSecOps baseline automated security patch baseline"
      && aws_ssm_patch_baseline.this.operating_system == "AMAZON_LINUX_2023"
      && aws_ssm_patch_baseline.this.approved_patches_compliance_level == "CRITICAL"
      && one(aws_ssm_patch_baseline.this.approval_rule).approve_after_days == 7
      && one(aws_ssm_patch_baseline.this.approval_rule).compliance_level == "CRITICAL"
      && !one(aws_ssm_patch_baseline.this.approval_rule).enable_non_security
      && toset([for filter in one(aws_ssm_patch_baseline.this.approval_rule).patch_filter : "${filter.key}=${join(",", sort(filter.values))}"]) == toset(["PRODUCT=*", "CLASSIFICATION=Security", "SEVERITY=Critical,Important"])
      && aws_ssm_patch_baseline.this.tags["Name"] == "devsecops-baseline-patch-baseline"
    )
    error_message = "By default the patch baseline must approve only Critical and Important security patches for Amazon Linux 2023 after seven days."
  }

  assert {
    condition = (
      length(aws_ssm_patch_group.this) == 1
      && aws_ssm_patch_group.this[0].baseline_id == aws_ssm_patch_baseline.this.id
      && aws_ssm_patch_group.this[0].patch_group == "devsecops-baseline"
      && output.patch_group_id == aws_ssm_patch_group.this[0].id
    )
    error_message = "By default the patch baseline must be registered with the devsecops-baseline patch group."
  }

  assert {
    condition = (
      aws_iam_role.ssm_maintenance.name == "devsecops-baseline-ssm-maintenance-us-east-1"
      && aws_iam_role.ssm_maintenance.assume_role_policy == data.aws_iam_policy_document.ssm_maintenance_assume_role.json
      && aws_iam_role.ssm_maintenance.tags["Name"] == "devsecops-baseline-ssm-maintenance-us-east-1"
      && aws_iam_role_policy.ssm_maintenance.name == "devsecops-baseline-ssm-maintenance-least-privilege"
      && aws_iam_role_policy.ssm_maintenance.role == aws_iam_role.ssm_maintenance.id
    )
    error_message = "The maintenance window IAM role must be named after name_prefix and carry the module's own trust policy and inline policy."
  }

  assert {
    condition = (
      aws_ssm_maintenance_window.this.name == "devsecops-baseline-patch-window"
      && aws_ssm_maintenance_window.this.schedule == "cron(0 3 ? * SUN *)"
      && aws_ssm_maintenance_window.this.schedule_timezone == "UTC"
      && aws_ssm_maintenance_window.this.duration == 3
      && aws_ssm_maintenance_window.this.cutoff == 1
      && !aws_ssm_maintenance_window.this.allow_unassociated_targets
      && aws_ssm_maintenance_window.this.enabled
      && aws_ssm_maintenance_window.this.tags["Name"] == "devsecops-baseline-patch-window"
    )
    error_message = "By default the maintenance window must run weekly on Sunday at 03:00 UTC for three hours and never act on unassociated targets."
  }

  assert {
    condition = (
      aws_ssm_maintenance_window_target.this.window_id == aws_ssm_maintenance_window.this.id
      && aws_ssm_maintenance_window_target.this.name == "devsecops-baseline-patch-targets"
      && aws_ssm_maintenance_window_target.this.resource_type == "INSTANCE"
      && one(aws_ssm_maintenance_window_target.this.targets).key == "tag:Patch Group"
      && toset(one(aws_ssm_maintenance_window_target.this.targets).values) == toset(["devsecops-baseline"])
    )
    error_message = "By default the maintenance window must target only instances tagged 'Patch Group' = devsecops-baseline."
  }

  assert {
    condition = (
      aws_ssm_maintenance_window_task.this.window_id == aws_ssm_maintenance_window.this.id
      && aws_ssm_maintenance_window_task.this.name == "devsecops-baseline-run-patch-baseline"
      && aws_ssm_maintenance_window_task.this.task_type == "RUN_COMMAND"
      && aws_ssm_maintenance_window_task.this.task_arn == "AWS-RunPatchBaseline"
      && aws_ssm_maintenance_window_task.this.priority == 1
      && aws_ssm_maintenance_window_task.this.service_role_arn == aws_iam_role.ssm_maintenance.arn
      && aws_ssm_maintenance_window_task.this.max_concurrency == "25%"
      && aws_ssm_maintenance_window_task.this.max_errors == "10%"
      && one(aws_ssm_maintenance_window_task.this.targets).key == "WindowTargetIds"
      && toset(one(aws_ssm_maintenance_window_task.this.targets).values) == toset([aws_ssm_maintenance_window_target.this.id])
      && one(one(aws_ssm_maintenance_window_task.this.task_invocation_parameters).run_command_parameters).timeout_seconds == 600
      && tomap({ for parameter in one(one(aws_ssm_maintenance_window_task.this.task_invocation_parameters).run_command_parameters).parameter : parameter.name => one(parameter.values) }) == tomap({ Operation = "Install", RebootOption = "NoReboot" })
    )
    error_message = "By default the window must run AWS-RunPatchBaseline with operation Install through the module's IAM role, without rebooting."
  }

  assert {
    condition = (
      output.patch_baseline_id == aws_ssm_patch_baseline.this.id
      && output.patch_baseline_arn == aws_ssm_patch_baseline.this.arn
      && output.maintenance_window_id == aws_ssm_maintenance_window.this.id
      && output.maintenance_window_target_id == aws_ssm_maintenance_window_target.this.id
      && output.maintenance_window_task_id == aws_ssm_maintenance_window_task.this.id
      && output.service_role_arn == aws_iam_role.ssm_maintenance.arn
    )
    error_message = "The module outputs must expose the patch baseline, maintenance window, target, task, and service role it created."
  }
}

run "policy_invariants" {
  command = plan

  assert {
    condition = alltrue([
      for statement in data.aws_iam_policy_document.ssm_maintenance_assume_role.statement : alltrue([
        for principal in statement.principals : principal.type != "*" && alltrue([
          for identifier in principal.identifiers : !strcontains(identifier, "*") && !strcontains(identifier, "$${")
        ])
      ])
    ])
    error_message = "The maintenance window IAM trust policy must never carry a wildcard or unvalidated principal."
  }

  assert {
    condition = (
      length(data.aws_iam_policy_document.ssm_maintenance_assume_role.statement) == 1
      && toset(data.aws_iam_policy_document.ssm_maintenance_assume_role.statement[0].actions) == toset(["sts:AssumeRole"])
      && [for principal in data.aws_iam_policy_document.ssm_maintenance_assume_role.statement[0].principals : principal.type] == ["Service"]
      && toset(flatten([for principal in data.aws_iam_policy_document.ssm_maintenance_assume_role.statement[0].principals : principal.identifiers])) == toset(["ssm.amazonaws.com"])
      && toset(flatten([for c in data.aws_iam_policy_document.ssm_maintenance_assume_role.statement[0].condition : c.values if c.test == "StringEquals" && c.variable == "aws:SourceAccount"])) == toset(["123456789012"])
      && toset(flatten([for c in data.aws_iam_policy_document.ssm_maintenance_assume_role.statement[0].condition : c.values if c.test == "ArnLike" && c.variable == "aws:SourceArn"])) == toset(["arn:aws:ssm:us-east-1:123456789012:*"])
    )
    error_message = "The maintenance window IAM role must be assumable only by the SSM service principal of the current account."
  }

  assert {
    condition = alltrue([
      for action in flatten([for statement in data.aws_iam_policy_document.ssm_maintenance.statement : statement.actions]) : !strcontains(action, "*") && !strcontains(action, "?")
    ])
    error_message = "The maintenance window IAM role policy must never grant a wildcard action."
  }

  assert {
    condition = (
      [for statement in data.aws_iam_policy_document.ssm_maintenance.statement : statement.sid] == [
        "AllowRunPatchBaselineDocument",
        "AllowSendCommandOnTaggedInstancesOnly",
        "AllowReadPatchCommandStatus",
        "AllowResolveInstanceTagTargets",
      ]
      && alltrue([for statement in data.aws_iam_policy_document.ssm_maintenance.statement : length(statement.principals) == 0])
      && toset(data.aws_iam_policy_document.ssm_maintenance.statement[0].actions) == toset(["ssm:SendCommand"])
      && toset(data.aws_iam_policy_document.ssm_maintenance.statement[0].resources) == toset(["arn:aws:ssm:us-east-1::document/AWS-RunPatchBaseline"])
    )
    error_message = "The maintenance window IAM role policy must only run the AWS-RunPatchBaseline document."
  }

  assert {
    condition = (
      toset(data.aws_iam_policy_document.ssm_maintenance.statement[1].actions) == toset(["ssm:SendCommand", "ssm:CancelCommand"])
      && toset(data.aws_iam_policy_document.ssm_maintenance.statement[1].resources) == toset(["arn:aws:ec2:us-east-1:123456789012:instance/*"])
      && toset(flatten([for c in data.aws_iam_policy_document.ssm_maintenance.statement[1].condition : c.values if c.test == "StringEquals" && c.variable == "aws:ResourceTag/Patch Group"])) == toset(["devsecops-baseline"])
    )
    error_message = "The maintenance window IAM role policy may only send and cancel commands on instances carrying the target tag."
  }

  assert {
    condition = (
      toset(data.aws_iam_policy_document.ssm_maintenance.statement[2].actions) == toset(["ssm:GetCommandInvocation", "ssm:ListCommandInvocations", "ssm:ListCommands"])
      && toset(data.aws_iam_policy_document.ssm_maintenance.statement[2].resources) == toset(["arn:aws:ssm:us-east-1:123456789012:*"])
      && toset(data.aws_iam_policy_document.ssm_maintenance.statement[3].actions) == toset(["ec2:DescribeInstanceStatus", "ec2:DescribeInstances", "ssm:DescribeInstanceInformation", "tag:GetResources"])
      && toset(data.aws_iam_policy_document.ssm_maintenance.statement[3].resources) == toset(["*"])
    )
    error_message = "Wildcard resources in the maintenance window IAM role policy must be limited to read-only command status, instance, and tag lookups."
  }
}

run "name_prefix" {
  command = plan

  variables {
    name_prefix = "acme-prod"
  }

  assert {
    condition = (
      aws_ssm_patch_baseline.this.name == "acme-prod-patch-baseline"
      && aws_iam_role.ssm_maintenance.name == "acme-prod-ssm-maintenance-us-east-1"
      && aws_iam_role_policy.ssm_maintenance.name == "acme-prod-ssm-maintenance-least-privilege"
      && aws_ssm_maintenance_window.this.name == "acme-prod-patch-window"
      && aws_ssm_maintenance_window_target.this.name == "acme-prod-patch-targets"
      && aws_ssm_maintenance_window_task.this.name == "acme-prod-run-patch-baseline"
    )
    error_message = "name_prefix must prefix the patch baseline, IAM role, inline policy, maintenance window, target, and task names."
  }
}

run "patch_baseline_name" {
  command = plan

  variables {
    patch_baseline_name = "acme-prod-linux"
  }

  assert {
    condition = (
      aws_ssm_patch_baseline.this.name == "acme-prod-linux"
      && aws_ssm_patch_baseline.this.tags["Name"] == "acme-prod-linux"
    )
    error_message = "patch_baseline_name must override the default patch baseline name and its Name tag."
  }
}

run "patch_baseline_description" {
  command = plan

  variables {
    patch_baseline_description = "Acme Linux security patches"
  }

  assert {
    condition     = aws_ssm_patch_baseline.this.description == "Acme Linux security patches"
    error_message = "patch_baseline_description must set the description of the patch baseline."
  }
}

run "operating_system" {
  command = plan

  variables {
    operating_system = "UBUNTU"
  }

  assert {
    condition     = aws_ssm_patch_baseline.this.operating_system == "UBUNTU"
    error_message = "operating_system must set the operating system targeted by the patch baseline."
  }
}

run "approve_after_days" {
  command = plan

  variables {
    approve_after_days = 14
  }

  assert {
    condition     = one(aws_ssm_patch_baseline.this.approval_rule).approve_after_days == 14
    error_message = "approve_after_days must set how many days patches wait before approval."
  }
}

run "compliance_level" {
  command = plan

  variables {
    compliance_level = "HIGH"
  }

  assert {
    condition = (
      aws_ssm_patch_baseline.this.approved_patches_compliance_level == "HIGH"
      && one(aws_ssm_patch_baseline.this.approval_rule).compliance_level == "HIGH"
    )
    error_message = "compliance_level must set the compliance level of approved patches in the baseline and its approval rule."
  }
}

run "enable_non_security" {
  command = plan

  variables {
    enable_non_security = true
  }

  assert {
    condition     = one(aws_ssm_patch_baseline.this.approval_rule).enable_non_security
    error_message = "enable_non_security must control whether the approval rule also approves non-security updates."
  }
}

run "patch_filters" {
  command = plan

  variables {
    patch_filters = [
      { key = "PRODUCT", values = ["Ubuntu22.04"] },
      { key = "CLASSIFICATION", values = ["Security"] },
    ]
  }

  assert {
    condition     = toset([for filter in one(aws_ssm_patch_baseline.this.approval_rule).patch_filter : "${filter.key}=${join(",", sort(filter.values))}"]) == toset(["PRODUCT=Ubuntu22.04", "CLASSIFICATION=Security"])
    error_message = "patch_filters must set the patch filters of the baseline's approval rule."
  }
}

run "register_patch_group" {
  command = plan

  variables {
    register_patch_group = false
  }

  assert {
    condition = (
      length(aws_ssm_patch_group.this) == 0
      && output.patch_group_id == null
    )
    error_message = "register_patch_group = false must not register the patch baseline with any patch group."
  }
}

run "patch_group" {
  command = plan

  variables {
    patch_group = "prod-linux"
  }

  assert {
    condition     = aws_ssm_patch_group.this[0].patch_group == "prod-linux"
    error_message = "patch_group must name the patch group the baseline is registered with."
  }
}

run "schedule" {
  command = plan

  variables {
    schedule = "rate(7 days)"
  }

  assert {
    condition     = aws_ssm_maintenance_window.this.schedule == "rate(7 days)"
    error_message = "schedule must set the schedule expression of the maintenance window."
  }
}

run "schedule_timezone" {
  command = plan

  variables {
    schedule_timezone = "America/New_York"
  }

  assert {
    condition     = aws_ssm_maintenance_window.this.schedule_timezone == "America/New_York"
    error_message = "schedule_timezone must set the timezone of the maintenance window schedule."
  }
}

run "window_duration_hours" {
  command = plan

  variables {
    window_duration_hours = 5
  }

  assert {
    condition     = aws_ssm_maintenance_window.this.duration == 5
    error_message = "window_duration_hours must set the duration of the maintenance window."
  }
}

run "window_cutoff_hours" {
  command = plan

  variables {
    window_cutoff_hours = 2
  }

  assert {
    condition     = aws_ssm_maintenance_window.this.cutoff == 2
    error_message = "window_cutoff_hours must set the cutoff of the maintenance window."
  }
}

run "maintenance_window_enabled" {
  command = plan

  variables {
    maintenance_window_enabled = false
  }

  assert {
    condition     = !aws_ssm_maintenance_window.this.enabled
    error_message = "maintenance_window_enabled must control whether the maintenance window is enabled."
  }
}

run "target_tag_key" {
  command = plan

  variables {
    target_tag_key = "Patching"
  }

  assert {
    condition = (
      one(aws_ssm_maintenance_window_target.this.targets).key == "tag:Patching"
      && toset(flatten([for c in data.aws_iam_policy_document.ssm_maintenance.statement[1].condition : c.values if c.variable == "aws:ResourceTag/Patching"])) == toset(["devsecops-baseline"])
      && length([for c in data.aws_iam_policy_document.ssm_maintenance.statement[1].condition : c if c.variable == "aws:ResourceTag/Patch Group"]) == 0
    )
    error_message = "target_tag_key must select the maintenance window targets and the tag the IAM role policy is conditioned on."
  }
}

run "target_tag_values" {
  command = plan

  variables {
    target_tag_values = ["prod-linux", "stage-linux"]
  }

  assert {
    condition = (
      toset(one(aws_ssm_maintenance_window_target.this.targets).values) == toset(["prod-linux", "stage-linux"])
      && toset(flatten([for c in data.aws_iam_policy_document.ssm_maintenance.statement[1].condition : c.values if c.test == "StringEquals" && c.variable == "aws:ResourceTag/Patch Group"])) == toset(["prod-linux", "stage-linux"])
    )
    error_message = "target_tag_values must select the maintenance window targets and scope the IAM role policy to the same instances."
  }
}

run "patch_operation" {
  command = plan

  variables {
    patch_operation = "Scan"
  }

  assert {
    condition     = tomap({ for parameter in one(one(aws_ssm_maintenance_window_task.this.task_invocation_parameters).run_command_parameters).parameter : parameter.name => one(parameter.values) }).Operation == "Scan"
    error_message = "patch_operation must set the Operation parameter passed to AWS-RunPatchBaseline."
  }
}

run "reboot_option" {
  command = plan

  variables {
    reboot_option = "RebootIfNeeded"
  }

  assert {
    condition     = tomap({ for parameter in one(one(aws_ssm_maintenance_window_task.this.task_invocation_parameters).run_command_parameters).parameter : parameter.name => one(parameter.values) }).RebootOption == "RebootIfNeeded"
    error_message = "reboot_option must set the RebootOption parameter passed to AWS-RunPatchBaseline."
  }
}

run "max_concurrency" {
  command = plan

  variables {
    max_concurrency = "10%"
  }

  assert {
    condition     = aws_ssm_maintenance_window_task.this.max_concurrency == "10%"
    error_message = "max_concurrency must set how many targets run the patching task in parallel."
  }
}

run "max_errors" {
  command = plan

  variables {
    max_errors = "5%"
  }

  assert {
    condition     = aws_ssm_maintenance_window_task.this.max_errors == "5%"
    error_message = "max_errors must set how many targets may fail before the patching task stops."
  }
}

run "task_priority" {
  command = plan

  variables {
    task_priority = 5
  }

  assert {
    condition     = aws_ssm_maintenance_window_task.this.priority == 5
    error_message = "task_priority must set the priority of the patching task within the maintenance window."
  }
}

run "command_timeout_seconds" {
  command = plan

  variables {
    command_timeout_seconds = 3600
  }

  assert {
    condition     = one(one(aws_ssm_maintenance_window_task.this.task_invocation_parameters).run_command_parameters).timeout_seconds == 3600
    error_message = "command_timeout_seconds must set the timeout of the AWS-RunPatchBaseline command invocation."
  }
}

run "tags" {
  command = plan

  variables {
    tags = { Environment = "production", Owner = "platform" }
  }

  assert {
    condition = (
      aws_ssm_patch_baseline.this.tags == tomap({ Name = "devsecops-baseline-patch-baseline", Environment = "production", Owner = "platform" })
      && aws_iam_role.ssm_maintenance.tags == tomap({ Name = "devsecops-baseline-ssm-maintenance-us-east-1", Environment = "production", Owner = "platform" })
      && aws_ssm_maintenance_window.this.tags == tomap({ Name = "devsecops-baseline-patch-window", Environment = "production", Owner = "platform" })
    )
    error_message = "tags must be merged onto the patch baseline, IAM role, and maintenance window without overriding the module's own Name tags."
  }
}

run "rejects_wildcard_target_tag_key" {
  command = plan

  variables {
    target_tag_key = "Patch*"
  }

  expect_failures = [var.target_tag_key]
}

run "rejects_wildcard_target_tag_values" {
  command = plan

  variables {
    target_tag_values = ["*"]
  }

  expect_failures = [var.target_tag_values]
}

run "rejects_cutoff_not_shorter_than_window" {
  command = plan

  variables {
    window_duration_hours = 2
    window_cutoff_hours   = 2
  }

  expect_failures = [aws_ssm_maintenance_window.this]
}

run "rejects_schedule_without_cron_or_rate" {
  command = plan

  variables {
    schedule = "every sunday at 03:00"
  }

  expect_failures = [var.schedule]
}
