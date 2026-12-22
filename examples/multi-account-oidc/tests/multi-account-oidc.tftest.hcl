mock_provider "aws" {
  # The module renders its trust policy with the aws_iam_policy_document data
  # source. Its mocked json is not valid JSON, which aws_iam_role rejects at plan time.
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{}"
    }
  }

  mock_resource "aws_iam_role" {
    defaults = {
      arn       = "arn:aws:iam::111111111111:role/acme-deploy-github-hop"
      unique_id = "created-through-default-provider"
    }
  }

  mock_resource "aws_iam_role_policy" {
    defaults = {
      id = "created-through-default-provider"
    }
  }
}

mock_provider "aws" {
  alias = "target"

  mock_resource "aws_iam_role" {
    defaults = {
      arn       = "arn:aws:iam::222222222222:role/acme-prod-github-deploy"
      unique_id = "created-through-target-provider"
    }
  }

  mock_resource "aws_iam_role_policy_attachment" {
    defaults = {
      id = "created-through-target-provider"
    }
  }
}

# The GitHub Actions role and the hop role share the default provider, so they
# would otherwise be mocked with identical ARNs.
override_resource {
  target = module.github_actions_oidc.aws_iam_role.github_actions
  values = {
    arn = "arn:aws:iam::111111111111:role/acme-deploy-github-actions-oidc"
  }
}

run "hop_role_trusts_the_github_actions_role_and_may_only_assume_the_target_role" {
  command = plan

  assert {
    condition     = jsondecode(aws_iam_role.hop.assume_role_policy).Statement == [{ Sid = "AllowGitHubActionsRole", Effect = "Allow", Action = "sts:AssumeRole", Principal = { AWS = ["arn:aws:iam::111111111111:role/acme-deploy-github-actions-oidc"] } }]
    error_message = "The hop role must trust only the GitHub Actions role."
  }

  assert {
    condition     = jsondecode(aws_iam_role_policy.hop.policy).Statement == [{ Sid = "AllowAssumeTargetRole", Effect = "Allow", Action = "sts:AssumeRole", Resource = "arn:aws:iam::222222222222:role/acme-prod-github-deploy" }]
    error_message = "The hop role must be granted only sts:AssumeRole on the target role ARN."
  }

  assert {
    condition     = aws_iam_role.hop.unique_id == "created-through-default-provider" && aws_iam_role_policy.hop.id == "created-through-default-provider"
    error_message = "The hop role and its inline policy must be created in the deploy account."
  }

  assert {
    condition     = length(aws_iam_role_policy_attachment.target) == 0
    error_message = "No policies may be attached to the target role by default."
  }
}

run "target_role_trusts_only_the_hop_role_with_the_external_id" {
  command = plan

  assert {
    condition     = jsondecode(aws_iam_role.target.assume_role_policy).Statement[0].Principal == { AWS = ["arn:aws:iam::111111111111:role/acme-deploy-github-hop"] }
    error_message = "The target role must trust only the deploy-account hop role."
  }

  assert {
    condition     = jsondecode(aws_iam_role.target.assume_role_policy).Statement == [{ Sid = "AllowDeployAccountHopRole", Effect = "Allow", Action = "sts:AssumeRole", Principal = { AWS = [aws_iam_role.hop.arn] }, Condition = { StringEquals = { "sts:ExternalId" = "deploy-from-acme-prod" } } }]
    error_message = "The target role must allow only sts:AssumeRole from the hop role when sts:ExternalId matches external_id."
  }

  assert {
    condition     = aws_iam_role.target.unique_id == "created-through-target-provider"
    error_message = "The target role must be created through the aliased aws.target provider."
  }

  assert {
    condition     = aws_iam_role.target.name == "acme-prod-github-deploy" && aws_iam_role.target.arn == var.target_role_arn
    error_message = "The target role must be created at exactly target_role_arn, the ARN the hop role is allowed to assume."
  }
}

run "outputs_and_workflow_snippet_describe_the_hop_chain" {
  command = plan

  assert {
    condition = (
      output.github_actions_role_arn == "arn:aws:iam::111111111111:role/acme-deploy-github-actions-oidc"
      && output.hop_role_arn == "arn:aws:iam::111111111111:role/acme-deploy-github-hop"
      && output.target_role_arn == "arn:aws:iam::222222222222:role/acme-prod-github-deploy"
    )
    error_message = "Outputs must expose the ARN of each role in the chain."
  }

  assert {
    condition = (
      strcontains(output.workflow_snippet, "role-to-assume: arn:aws:iam::111111111111:role/acme-deploy-github-actions-oidc")
      && strcontains(output.workflow_snippet, "EXTERNAL_ID: deploy-from-acme-prod")
      && alltrue([
        for line in split("\n", output.workflow_snippet) :
        strcontains(line, "--role-arn") ? strcontains(line, "--external-id") == strcontains(line, "TARGET_ROLE_ARN") : true
      ])
    )
    error_message = "The snippet must start from the GitHub Actions role and pass the external ID only when assuming the target role."
  }
}

run "target_policy_arns_are_attached_in_the_target_account" {
  command = plan

  variables {
    target_policy_arns = [
      "arn:aws:iam::222222222222:policy/acme-prod-deploy",
      "arn:aws:iam::aws:policy/ReadOnlyAccess",
    ]
  }

  assert {
    condition = (
      toset(keys(aws_iam_role_policy_attachment.target)) == toset(["arn:aws:iam::222222222222:policy/acme-prod-deploy", "arn:aws:iam::aws:policy/ReadOnlyAccess"])
      && alltrue([
        for attachment in aws_iam_role_policy_attachment.target :
        attachment.role == aws_iam_role.target.name && attachment.id == "created-through-target-provider"
      ])
    )
    error_message = "Every target_policy_arns entry must be attached to the target role in the target account."
  }
}

# Negative cases run last: a failing run block skips the rest of the file.
run "rejects_account_id_that_is_not_12_digits" {
  command = plan

  variables {
    target_account_id = "22222222222"
  }

  expect_failures = [var.target_account_id]
}

run "rejects_blank_external_id" {
  command = plan

  variables {
    external_id = "   "
  }

  expect_failures = [var.external_id]
}

run "rejects_target_role_arn_outside_the_target_account" {
  command = plan

  variables {
    target_role_arn = "arn:aws:iam::333333333333:role/acme-prod-github-deploy"
  }

  expect_failures = [aws_iam_role.target]
}
