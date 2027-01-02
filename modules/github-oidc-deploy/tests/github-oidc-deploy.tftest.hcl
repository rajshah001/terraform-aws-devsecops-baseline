mock_provider "aws" {
  mock_resource "aws_iam_openid_connect_provider" {
    defaults = {
      arn = "arn:aws:iam::111111111111:oidc-provider/token.actions.githubusercontent.com"
    }
  }

  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }
}

# ------------------------------------------------------------------------------
# Exact trust policies (plan succeeds, both roles scoped to exact sub claims)
# ------------------------------------------------------------------------------

run "plan_succeeds_with_defaults" {
  command = plan

  variables {
    github_repository = "example-org/example-infrastructure"
    apply_environment = "production"
  }

  assert {
    condition     = aws_iam_openid_connect_provider.github[0].url == "https://token.actions.githubusercontent.com"
    error_message = "The OIDC provider must point at GitHub's token endpoint."
  }

  assert {
    condition     = aws_iam_openid_connect_provider.github[0].client_id_list == toset(["sts.amazonaws.com"])
    error_message = "The OIDC provider must only allow the sts.amazonaws.com audience."
  }
}

run "plan_role_trusts_only_exact_protected_branches" {
  command = plan

  variables {
    github_repository = "example-org/example-infrastructure"
    apply_environment = "production"
  }

  assert {
    condition = jsondecode(aws_iam_role.plan.assume_role_policy) == {
      Version = "2012-10-17"
      Statement = [
        {
          Sid       = "GitHubOidcPlanTrust"
          Effect    = "Allow"
          Action    = "sts:AssumeRoleWithWebIdentity"
          Principal = { Federated = ["arn:aws:iam::111111111111:oidc-provider/token.actions.githubusercontent.com"] }
          Condition = {
            StringEquals = {
              "token.actions.githubusercontent.com:aud" = ["sts.amazonaws.com"]
              "token.actions.githubusercontent.com:sub" = ["repo:example-org/example-infrastructure:ref:refs/heads/main"]
            }
          }
        },
      ]
    }
    error_message = "Plan role trust policy must only allow the exact audience and exact protected branch subjects."
  }

  assert {
    condition     = !strcontains(aws_iam_role.plan.assume_role_policy, "environment:")
    error_message = "Plan role must never trust the environment-gated apply subject."
  }
}

run "apply_role_trusts_only_exact_environment" {
  command = plan

  variables {
    github_repository = "example-org/example-infrastructure"
    apply_environment = "production"
  }

  assert {
    condition = jsondecode(aws_iam_role.apply.assume_role_policy) == {
      Version = "2012-10-17"
      Statement = [
        {
          Sid       = "GitHubOidcApplyTrust"
          Effect    = "Allow"
          Action    = "sts:AssumeRoleWithWebIdentity"
          Principal = { Federated = ["arn:aws:iam::111111111111:oidc-provider/token.actions.githubusercontent.com"] }
          Condition = {
            StringEquals = {
              "token.actions.githubusercontent.com:aud" = ["sts.amazonaws.com"]
              "token.actions.githubusercontent.com:sub" = ["repo:example-org/example-infrastructure:environment:production"]
            }
          }
        },
      ]
    }
    error_message = "Apply role trust policy must only allow the exact audience and exact environment subject."
  }

  assert {
    condition     = !strcontains(aws_iam_role.apply.assume_role_policy, "ref:refs/heads/main")
    error_message = "Apply role must never trust a branch subject; a branch push is not environment gated."
  }
}

run "trust_policies_never_use_pattern_matching" {
  command = plan

  variables {
    github_repository = "example-org/example-infrastructure"
    apply_environment = "production"
  }

  assert {
    condition = alltrue([
      for policy in [aws_iam_role.plan.assume_role_policy, aws_iam_role.apply.assume_role_policy] :
      !strcontains(policy, "StringLike") &&
      !strcontains(policy, "StringEqualsIgnoreCase") &&
      !strcontains(policy, "*") &&
      !strcontains(policy, "?") &&
      length(jsondecode(policy).Statement) == 1
    ])
    error_message = "Trust policies must match subjects exactly: no pattern operators, no wildcards, one statement."
  }
}

# ------------------------------------------------------------------------------
# Role hardening inputs
# ------------------------------------------------------------------------------

run "plan_role_is_read_only_and_apply_role_starts_with_no_permissions" {
  command = plan

  variables {
    github_repository = "example-org/example-infrastructure"
    apply_environment = "production"
  }

  assert {
    condition     = [for attachment in aws_iam_role_policy_attachment.plan : attachment.policy_arn] == ["arn:aws:iam::aws:policy/ReadOnlyAccess"]
    error_message = "Plan role must default to the AWS-managed ReadOnlyAccess policy."
  }

  assert {
    condition     = length(aws_iam_role_policy_attachment.apply) == 0
    error_message = "Apply role must start with zero permissions until explicit policies are attached."
  }

  assert {
    condition     = aws_iam_role.plan.max_session_duration == 3600 && aws_iam_role.apply.max_session_duration == 3600
    error_message = "Both deploy roles must default to a 3600 second maximum session duration."
  }

  assert {
    condition     = aws_iam_role.plan.permissions_boundary == null && aws_iam_role.apply.permissions_boundary == null
    error_message = "Deploy roles must not set a permissions boundary unless one is provided."
  }
}

run "roles_honour_session_duration_boundary_and_policies" {
  command = plan

  variables {
    github_repository         = "example-org/example-infrastructure"
    apply_environment         = "production"
    max_session_duration      = 7200
    permissions_boundary_arn  = "arn:aws:iam::111111111111:policy/terraform-deploy-boundary"
    plan_managed_policy_arns  = ["arn:aws:iam::111111111111:policy/terraform-plan-readonly"]
    apply_managed_policy_arns = ["arn:aws:iam::111111111111:policy/terraform-apply"]
  }

  assert {
    condition = alltrue([
      for role in [aws_iam_role.plan, aws_iam_role.apply] :
      role.max_session_duration == 7200 && role.permissions_boundary == "arn:aws:iam::111111111111:policy/terraform-deploy-boundary"
    ])
    error_message = "Session duration and permissions boundary must apply to both deploy roles."
  }

  assert {
    condition     = [for attachment in aws_iam_role_policy_attachment.plan : attachment.policy_arn] == ["arn:aws:iam::111111111111:policy/terraform-plan-readonly"]
    error_message = "Plan role must use the caller-supplied read-only policy instead of ReadOnlyAccess."
  }

  assert {
    condition     = [for attachment in aws_iam_role_policy_attachment.apply : attachment.policy_arn] == ["arn:aws:iam::111111111111:policy/terraform-apply"]
    error_message = "Apply role must attach exactly the caller-supplied deploy policies."
  }
}

run "multiple_protected_branches_stay_exact" {
  command = plan

  variables {
    github_repository = "example-org/example-infrastructure"
    apply_environment = "production"
    plan_branches     = ["release", "main"]
  }

  assert {
    condition     = jsondecode(aws_iam_role.plan.assume_role_policy).Statement[0].Condition.StringEquals["token.actions.githubusercontent.com:sub"] == ["repo:example-org/example-infrastructure:ref:refs/heads/main", "repo:example-org/example-infrastructure:ref:refs/heads/release"]
    error_message = "Plan role must list each protected branch as its own exact subject."
  }
}

run "existing_provider_is_reused" {
  command = plan

  variables {
    github_repository          = "example-org/example-infrastructure"
    apply_environment          = "production"
    create_oidc_provider       = false
    existing_oidc_provider_arn = "arn:aws:iam::111111111111:oidc-provider/token.actions.githubusercontent.com"
  }

  assert {
    condition     = length(aws_iam_openid_connect_provider.github) == 0
    error_message = "No OIDC provider must be created when an existing provider ARN is supplied."
  }

  assert {
    condition = alltrue([
      for role in [aws_iam_role.plan, aws_iam_role.apply] :
      jsondecode(role.assume_role_policy).Statement[0].Principal.Federated == ["arn:aws:iam::111111111111:oidc-provider/token.actions.githubusercontent.com"]
    ])
    error_message = "Both deploy roles must trust the supplied existing OIDC provider."
  }
}

run "apply_succeeds_and_destroys_against_mocks" {
  command = apply

  variables {
    github_repository = "example-org/example-infrastructure"
    apply_environment = "production"
  }

  assert {
    condition     = aws_iam_role.plan.name == "devsecops-baseline-github-oidc-plan" && aws_iam_role.apply.name == "devsecops-baseline-github-oidc-apply"
    error_message = "Deploy roles must derive distinct names from name_prefix."
  }

  assert {
    condition     = output.plan_role_arn != null && output.apply_role_arn != null && output.oidc_provider_arn != null
    error_message = "Role ARN and provider ARN outputs must be populated after apply."
  }
}

# ------------------------------------------------------------------------------
# Overly broad subject wildcards must fail variable validation
# ------------------------------------------------------------------------------

run "reject_org_wildcard_repository" {
  command = plan

  variables {
    github_repository = "example-org/*"
    apply_environment = "production"
  }

  expect_failures = [var.github_repository]
}

run "reject_repo_suffix_wildcard_repository" {
  command = plan

  variables {
    github_repository = "example-org/infra-*"
    apply_environment = "production"
  }

  expect_failures = [var.github_repository]
}

run "reject_owner_wildcard_repository" {
  command = plan

  variables {
    github_repository = "*/example-infrastructure"
    apply_environment = "production"
  }

  expect_failures = [var.github_repository]
}

run "reject_all_repositories_wildcard" {
  command = plan

  variables {
    github_repository = "*"
    apply_environment = "production"
  }

  expect_failures = [var.github_repository]
}

run "reject_wildcard_protected_branch" {
  command = plan

  variables {
    github_repository = "example-org/example-infrastructure"
    apply_environment = "production"
    plan_branches     = ["*"]
  }

  expect_failures = [var.plan_branches]
}

run "reject_branch_prefix_wildcard" {
  command = plan

  variables {
    github_repository = "example-org/example-infrastructure"
    apply_environment = "production"
    plan_branches     = ["main", "release/*"]
  }

  expect_failures = [var.plan_branches]
}

run "reject_branch_single_character_wildcard" {
  command = plan

  variables {
    github_repository = "example-org/example-infrastructure"
    apply_environment = "production"
    plan_branches     = ["release-202?"]
  }

  expect_failures = [var.plan_branches]
}

run "reject_empty_protected_branches" {
  command = plan

  variables {
    github_repository = "example-org/example-infrastructure"
    apply_environment = "production"
    plan_branches     = []
  }

  expect_failures = [var.plan_branches]
}

run "reject_wildcard_environment" {
  command = plan

  variables {
    github_repository = "example-org/example-infrastructure"
    apply_environment = "*"
  }

  expect_failures = [var.apply_environment]
}

run "reject_environment_prefix_wildcard" {
  command = plan

  variables {
    github_repository = "example-org/example-infrastructure"
    apply_environment = "prod*"
  }

  expect_failures = [var.apply_environment]
}

run "reject_extra_claim_segment_in_environment" {
  command = plan

  variables {
    github_repository = "example-org/example-infrastructure"
    apply_environment = "production:ref:refs/heads/main"
  }

  expect_failures = [var.apply_environment]
}

run "reject_short_session_duration" {
  command = plan

  variables {
    github_repository    = "example-org/example-infrastructure"
    apply_environment    = "production"
    max_session_duration = 3599
  }

  expect_failures = [var.max_session_duration]
}

run "reject_fractional_session_duration" {
  command = plan

  variables {
    github_repository    = "example-org/example-infrastructure"
    apply_environment    = "production"
    max_session_duration = 3600.5
  }

  expect_failures = [var.max_session_duration]
}

run "reject_invalid_boundary_arn" {
  command = plan

  variables {
    github_repository        = "example-org/example-infrastructure"
    apply_environment        = "production"
    permissions_boundary_arn = "terraform-deploy-boundary"
  }

  expect_failures = [var.permissions_boundary_arn]
}

run "reject_non_policy_arn_on_apply_role" {
  command = plan

  variables {
    github_repository         = "example-org/example-infrastructure"
    apply_environment         = "production"
    apply_managed_policy_arns = ["arn:aws:iam::111111111111:role/terraform-apply"]
  }

  expect_failures = [var.apply_managed_policy_arns]
}

run "reject_missing_existing_provider_arn" {
  command = plan

  variables {
    github_repository    = "example-org/example-infrastructure"
    apply_environment    = "production"
    create_oidc_provider = false
  }

  expect_failures = [aws_iam_role.plan, aws_iam_role.apply]
}
