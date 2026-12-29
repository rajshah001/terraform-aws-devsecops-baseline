# OpenTofu tests for the github-actions-oidc module.
#
# Runs entirely offline against a mocked AWS provider: no credentials and no
# cloud calls. Happy-path runs assert plan outputs; negative runs assert that
# overly broad subject wildcards and invalid inputs fail validation.

# The mocked aws_iam_policy_document would otherwise synthesize a non-JSON
# string that aws_iam_role plan-time validation rejects, so pin a realistic
# trust-policy JSON as the mock value.
mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = <<-EOT
        {
          "Version": "2012-10-17",
          "Statement": [
            {
              "Sid": "AllowGitHubActionsOIDCForSingleRepository",
              "Effect": "Allow",
              "Action": "sts:AssumeRoleWithWebIdentity",
              "Principal": {
                "Federated": "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com"
              },
              "Condition": {
                "StringEquals": {
                  "token.actions.githubusercontent.com:aud": "sts.amazonaws.com",
                  "token.actions.githubusercontent.com:sub": "repo:example-org/example-infrastructure:ref:refs/heads/main"
                }
              }
            }
          ]
        }
      EOT
    }
  }
}

variables {
  name_prefix       = "acme-prod"
  github_repository = "example-org/example-infrastructure"
}

run "create_provider_and_role_with_default_subject" {
  command = plan

  assert {
    condition     = output.role_name == "acme-prod-github-actions-oidc"
    error_message = "role_name should default to '<name_prefix>-github-actions-oidc'."
  }

  assert {
    condition     = output.allowed_subjects == ["repo:example-org/example-infrastructure:ref:refs/heads/main"]
    error_message = "allowed_subjects should scope the 'sub' claim to the single repository's main branch by default."
  }

  assert {
    condition     = output.oidc_provider_arn != null
    error_message = "oidc_provider_arn should be produced when create_oidc_provider is true."
  }
}

run "supports_environment_and_pull_request_subjects" {
  command = plan

  variables {
    allowed_sub_suffixes = ["ref:refs/heads/main", "environment:production", "pull_request"]
  }

  assert {
    condition = output.allowed_subjects == [
      "repo:example-org/example-infrastructure:ref:refs/heads/main",
      "repo:example-org/example-infrastructure:environment:production",
      "repo:example-org/example-infrastructure:pull_request",
    ]
    error_message = "Every allowed subject must be prefixed with 'repo:<owner>/<repo>:' so scope never widens beyond the configured repository."
  }
}

run "reuses_existing_oidc_provider_arn" {
  command = plan

  variables {
    create_oidc_provider       = false
    existing_oidc_provider_arn = "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com"
  }

  assert {
    condition     = output.oidc_provider_arn == "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com"
    error_message = "oidc_provider_arn should pass through existing_oidc_provider_arn when create_oidc_provider is false."
  }

  assert {
    condition     = output.allowed_subjects == ["repo:example-org/example-infrastructure:ref:refs/heads/main"]
    error_message = "Reusing an existing provider must not alter the repository-scoped subjects."
  }
}

run "rejects_account_wide_repository_wildcard" {
  command = plan

  variables {
    github_repository = "*"
  }

  expect_failures = [var.github_repository]
}

run "rejects_org_wide_repository_wildcard" {
  command = plan

  variables {
    github_repository = "example-org/*"
  }

  expect_failures = [var.github_repository]
}

run "rejects_bare_star_subject_without_explicit_opt_in" {
  command = plan

  variables {
    allowed_sub_suffixes = ["*"]
  }

  expect_failures = [aws_iam_role.github_actions]
}

run "rejects_branch_wildcard_subject_without_explicit_opt_in" {
  command = plan

  variables {
    allowed_sub_suffixes = ["ref:refs/heads/*"]
  }

  expect_failures = [aws_iam_role.github_actions]
}

run "allows_opted_in_wildcard_subject_still_scoped_to_repository" {
  command = plan

  variables {
    allow_wildcard_subjects = true
    allowed_sub_suffixes    = ["ref:refs/heads/*"]
  }

  assert {
    condition     = output.allowed_subjects == ["repo:example-org/example-infrastructure:ref:refs/heads/*"]
    error_message = "Opted-in wildcard subjects must still be prefixed with the single configured repository."
  }
}

run "rejects_malformed_subject_suffix" {
  command = plan

  variables {
    allowed_sub_suffixes = ["not-a-subject-suffix"]
  }

  expect_failures = [var.allowed_sub_suffixes]
}

run "rejects_out_of_range_max_session_duration" {
  command = plan

  variables {
    max_session_duration = 60
  }

  expect_failures = [var.max_session_duration]
}

run "rejects_invalid_permissions_boundary_arn" {
  command = plan

  variables {
    permissions_boundary_arn = "not-an-arn"
  }

  expect_failures = [var.permissions_boundary_arn]
}
