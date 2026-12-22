mock_provider "aws" {}

# The trust policy is asserted through its config-set `statement` blocks. The
# computed `json` is overridden with a valid JSON object only so the provider's
# plan-time validation of aws_iam_role.assume_role_policy accepts the mock plan.
override_data {
  target = data.aws_iam_policy_document.assume_role
  values = {
    json = "{}"
  }
}

run "default_trust_policy_is_repository_scoped" {
  command = plan

  variables {
    github_repository = "example-org/example-repo"
  }

  assert {
    condition = (
      length(aws_iam_openid_connect_provider.github) == 1
      && aws_iam_openid_connect_provider.github[0].url == "https://token.actions.githubusercontent.com"
      && toset(aws_iam_openid_connect_provider.github[0].client_id_list) == toset(["sts.amazonaws.com"])
      && aws_iam_openid_connect_provider.github[0].tags["Name"] == "devsecops-baseline-github-actions-oidc"
    )
    error_message = "The module must create one GitHub OIDC provider for token.actions.githubusercontent.com with the sts.amazonaws.com client ID."
  }

  assert {
    condition = (
      length(data.aws_iam_policy_document.assume_role.statement) == 1
      && toset(data.aws_iam_policy_document.assume_role.statement[0].actions) == toset(["sts:AssumeRoleWithWebIdentity"])
      && [for p in data.aws_iam_policy_document.assume_role.statement[0].principals : p.type] == ["Federated"]
      && toset(flatten([for p in data.aws_iam_policy_document.assume_role.statement[0].principals : p.identifiers])) == toset([aws_iam_openid_connect_provider.github[0].arn])
    )
    error_message = "The role trust policy must grant sts:AssumeRoleWithWebIdentity to the module's own Federated OIDC provider and to no wildcard principal."
  }

  assert {
    condition = (
      [for c in data.aws_iam_policy_document.assume_role.statement[0].condition : c.test if c.variable == "token.actions.githubusercontent.com:aud"] == ["StringEquals"]
      && toset(flatten([for c in data.aws_iam_policy_document.assume_role.statement[0].condition : c.values if c.variable == "token.actions.githubusercontent.com:aud"])) == toset(["sts.amazonaws.com"])
    )
    error_message = "The role trust policy must pin the OIDC audience to sts.amazonaws.com."
  }

  assert {
    condition = (
      [for c in data.aws_iam_policy_document.assume_role.statement[0].condition : c.test if c.variable == "token.actions.githubusercontent.com:sub"] == ["StringEquals"]
      && toset(flatten([for c in data.aws_iam_policy_document.assume_role.statement[0].condition : c.values if c.variable == "token.actions.githubusercontent.com:sub"])) == toset(["repo:example-org/example-repo:ref:refs/heads/main"])
    )
    error_message = "The role trust policy must restrict the OIDC subject to the main branch of the single allowed repository."
  }

  assert {
    condition = (
      aws_iam_role.github_actions.name == "devsecops-baseline-github-actions-oidc"
      && aws_iam_role.github_actions.assume_role_policy == data.aws_iam_policy_document.assume_role.json
      && output.role_name == aws_iam_role.github_actions.name
      && output.oidc_provider_arn == aws_iam_openid_connect_provider.github[0].arn
      && output.allowed_subjects == ["repo:example-org/example-repo:ref:refs/heads/main"]
    )
    error_message = "The role must be named <name_prefix>-github-actions-oidc, use the module trust policy, and expose matching outputs."
  }

  assert {
    condition = (
      length(aws_iam_role_policy_attachment.managed) == 0
      && aws_iam_role.github_actions.permissions_boundary == null
      && aws_iam_role.github_actions.max_session_duration == 3600
    )
    error_message = "By default the role must carry no managed policies, no permissions boundary, and a one-hour maximum session."
  }
}

run "name_prefix" {
  command = plan

  variables {
    github_repository = "example-org/example-repo"
    name_prefix       = "acme-prod"
  }

  assert {
    condition = (
      output.role_name == "acme-prod-github-actions-oidc"
      && aws_iam_openid_connect_provider.github[0].tags["Name"] == "acme-prod-github-actions-oidc"
    )
    error_message = "name_prefix must prefix the default role name and the OIDC provider Name tag."
  }
}

run "github_repository" {
  command = plan

  variables {
    github_repository = "example-org/other-repo"
  }

  assert {
    condition = (
      toset(flatten([for c in data.aws_iam_policy_document.assume_role.statement[0].condition : c.values if c.variable == "token.actions.githubusercontent.com:sub"])) == toset(["repo:example-org/other-repo:ref:refs/heads/main"])
      && aws_iam_role.github_actions.tags["GitHubRepository"] == "example-org/other-repo"
    )
    error_message = "github_repository must scope the OIDC subject condition and be recorded on the role."
  }
}

run "allowed_sub_suffixes" {
  command = plan

  variables {
    github_repository    = "example-org/example-repo"
    allowed_sub_suffixes = ["environment:production", "pull_request"]
  }

  assert {
    condition = (
      [for c in data.aws_iam_policy_document.assume_role.statement[0].condition : c.test if c.variable == "token.actions.githubusercontent.com:sub"] == ["StringEquals"]
      && toset(flatten([for c in data.aws_iam_policy_document.assume_role.statement[0].condition : c.values if c.variable == "token.actions.githubusercontent.com:sub"])) == toset(["repo:example-org/example-repo:environment:production", "repo:example-org/example-repo:pull_request"])
      && toset(output.allowed_subjects) == toset(["repo:example-org/example-repo:environment:production", "repo:example-org/example-repo:pull_request"])
    )
    error_message = "allowed_sub_suffixes must each become an exact-match subject scoped to the single repository."
  }
}

run "allowed_sub_suffixes_wildcard" {
  command = plan

  variables {
    github_repository    = "example-org/example-repo"
    allowed_sub_suffixes = ["*"]
  }

  assert {
    condition = (
      [for c in data.aws_iam_policy_document.assume_role.statement[0].condition : c.test if c.variable == "token.actions.githubusercontent.com:sub"] == ["StringLike"]
      && toset(flatten([for c in data.aws_iam_policy_document.assume_role.statement[0].condition : c.values if c.variable == "token.actions.githubusercontent.com:sub"])) == toset(["repo:example-org/example-repo:*"])
    )
    error_message = "A wildcard subject suffix must switch the condition to StringLike while staying scoped to the single repository."
  }
}

run "create_oidc_provider" {
  command = plan

  variables {
    github_repository          = "example-org/example-repo"
    create_oidc_provider       = false
    existing_oidc_provider_arn = "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com"
  }

  assert {
    condition = (
      length(aws_iam_openid_connect_provider.github) == 0
      && output.oidc_provider_arn == "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com"
    )
    error_message = "create_oidc_provider = false must reuse the existing provider instead of creating a second one."
  }
}

run "existing_oidc_provider_arn" {
  command = plan

  variables {
    github_repository          = "example-org/example-repo"
    create_oidc_provider       = false
    existing_oidc_provider_arn = "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com"
  }

  assert {
    condition     = toset(flatten([for p in data.aws_iam_policy_document.assume_role.statement[0].principals : p.identifiers])) == toset([var.existing_oidc_provider_arn])
    error_message = "existing_oidc_provider_arn must be the sole Federated principal of the role trust policy."
  }
}

run "thumbprint_list" {
  command = plan

  variables {
    github_repository = "example-org/example-repo"
    thumbprint_list   = ["0123456789abcdef0123456789abcdef01234567"]
  }

  assert {
    condition     = toset(aws_iam_openid_connect_provider.github[0].thumbprint_list) == toset(var.thumbprint_list)
    error_message = "thumbprint_list must be passed through to the OIDC provider unchanged."
  }
}

run "role_name" {
  command = plan

  variables {
    github_repository = "example-org/example-repo"
    role_name         = "acme-deploy"
  }

  assert {
    condition = (
      aws_iam_role.github_actions.name == "acme-deploy"
      && aws_iam_role.github_actions.tags["Name"] == "acme-deploy"
      && output.role_name == "acme-deploy"
    )
    error_message = "role_name must override the default IAM role name."
  }
}

run "max_session_duration" {
  command = plan

  variables {
    github_repository    = "example-org/example-repo"
    max_session_duration = 7200
  }

  assert {
    condition     = aws_iam_role.github_actions.max_session_duration == 7200
    error_message = "max_session_duration must be applied to the IAM role."
  }
}

run "permissions_boundary_arn" {
  command = plan

  variables {
    github_repository        = "example-org/example-repo"
    permissions_boundary_arn = "arn:aws:iam::123456789012:policy/github-actions-boundary"
  }

  assert {
    condition     = aws_iam_role.github_actions.permissions_boundary == var.permissions_boundary_arn
    error_message = "permissions_boundary_arn must be attached as the permissions boundary of the role."
  }
}

run "managed_policy_arns" {
  command = plan

  variables {
    github_repository   = "example-org/example-repo"
    managed_policy_arns = ["arn:aws:iam::aws:policy/ReadOnlyAccess"]
  }

  assert {
    condition = (
      length(aws_iam_role_policy_attachment.managed) == 1
      && aws_iam_role_policy_attachment.managed["arn:aws:iam::aws:policy/ReadOnlyAccess"].policy_arn == "arn:aws:iam::aws:policy/ReadOnlyAccess"
      && aws_iam_role_policy_attachment.managed["arn:aws:iam::aws:policy/ReadOnlyAccess"].role == aws_iam_role.github_actions.name
    )
    error_message = "managed_policy_arns must be attached to the role, one attachment per ARN."
  }
}

run "tags" {
  command = plan

  variables {
    github_repository = "example-org/example-repo"
    tags              = { Environment = "production" }
  }

  assert {
    condition = (
      aws_iam_role.github_actions.tags["Environment"] == "production"
      && aws_iam_role.github_actions.tags["Name"] == "devsecops-baseline-github-actions-oidc"
      && aws_iam_openid_connect_provider.github[0].tags["Environment"] == "production"
    )
    error_message = "tags must be merged onto the IAM role and OIDC provider without overriding the module's own tags."
  }
}

run "rejects_wildcard_repository" {
  command = plan

  variables {
    github_repository = "example-org/*"
  }

  expect_failures = [var.github_repository]
}

run "rejects_path_traversal_repository" {
  command = plan

  variables {
    github_repository = "example-org/.."
  }

  expect_failures = [var.github_repository]
}
