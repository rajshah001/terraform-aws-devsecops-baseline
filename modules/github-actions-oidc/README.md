# github-actions-oidc

Keyless GitHub Actions to AWS federation: creates (or reuses) the `https://token.actions.githubusercontent.com` OIDC identity provider and a single IAM role whose trust policy is strictly scoped to one GitHub repository.

## Hardening Posture

- **Single repository scope.** `github_repository` must be an exact `owner/repo` value. Account-wide (`*`) and org-wide (`owner/*`) wildcards are rejected by variable validation — there is no opt-in.
- **Wildcard subjects require explicit opt-in.** Entries in `allowed_sub_suffixes` containing `*` or `?` (for example the repository-wide `*` or `ref:refs/heads/*`) fail planning unless `allow_wildcard_subjects = true`. Even when opted in, wildcards never widen scope beyond the single configured repository.
- **`aud` is pinned.** The trust policy requires `token.actions.githubusercontent.com:aud` to equal `sts.amazonaws.com` (`StringEquals`), and the OIDC provider accepts only that client ID.
- **Exact subjects by default.** The `sub` condition uses `StringEquals` on the configured subjects; it switches to `StringLike` only when wildcard subjects are explicitly opted in.
- **Zero default permissions.** `managed_policy_arns` defaults to `[]`; attach least-privilege policies explicitly and consider a `permissions_boundary_arn`.
- **Bounded sessions.** `max_session_duration` defaults to 3600 seconds (configurable 3600-43200).

## Usage

```hcl
module "github_actions_oidc" {
  source = "git::https://github.com/rajshah001/terraform-aws-devsecops-baseline.git//modules/github-actions-oidc?ref=v1.0.0"

  name_prefix          = "acme-prod"
  github_repository    = "example-org/example-infrastructure"
  allowed_sub_suffixes = ["ref:refs/heads/main"]
}
```

Each subject is assembled as `repo:<owner>/<repo>:<suffix>`, so the role above trusts only workflows on `main` of `example-org/example-infrastructure`. To trust a GitHub deployment environment as well:

```hcl
allowed_sub_suffixes = ["ref:refs/heads/main", "environment:production"]
```

To add a second repository role in the same AWS account, reuse the provider instead of creating a duplicate (AWS permits one provider per URL per account):

```hcl
module "github_actions_oidc_second_repo" {
  source = "git::https://github.com/rajshah001/terraform-aws-devsecops-baseline.git//modules/github-actions-oidc?ref=v1.0.0"

  name_prefix                = "acme-prod"
  github_repository          = "example-org/example-app"
  create_oidc_provider       = false
  existing_oidc_provider_arn = module.github_actions_oidc.oidc_provider_arn
}
```

## Multi-Account Role Assumption

GitHub can only federate directly into one AWS account per role, so the common pattern is: this module creates the federation role in a central identity account, and each target account trusts that role for `sts:AssumeRole`. Workflows then chain from the federation role into a per-account deployment role.

**1. Identity account (111111111111).** Deploy this module and grant the federation role permission to assume the target roles, for example by attaching a customer-managed policy through `managed_policy_arns`:

```hcl
managed_policy_arns = ["arn:aws:iam::111111111111:policy/github-actions-deploy-chaining"]
```

**2. Target account (222222222222).** Create a deployment role whose trust policy names the identity-account federation role, optionally tightened with an `aws:PrincipalOrgID` condition. `sts:TagSession` is required because the chained workflow step below passes session tags by default:

```hcl
data "aws_iam_policy_document" "github_deployment_trust" {
  statement {
    sid     = "AllowGitHubActionsFederationRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole", "sts:TagSession"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::111111111111:role/acme-prod-github-actions-oidc"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:PrincipalOrgID"
      values   = ["o-xxxxxxxxxx"]
    }
  }
}

resource "aws_iam_role" "github_deployment" {
  name                 = "github-actions-deploy"
  assume_role_policy   = data.aws_iam_policy_document.github_deployment_trust.json
  max_session_duration = 3600
}
```

**3. GitHub Actions workflow.** Two steps are needed: the first assumes the federation role via OIDC, and the second chains into the target-account role. `role-chaining: true` makes the action skip OIDC and call `sts:AssumeRole` with the credentials already in the environment, so it cannot be the only step:

```yaml
permissions:
  id-token: write # required to request the GitHub OIDC token
  contents: read

steps:
  - uses: aws-actions/configure-aws-credentials@v4 # pin both steps by commit SHA in production
    with:
      role-to-assume: arn:aws:iam::111111111111:role/acme-prod-github-actions-oidc
      aws-region: us-east-1

  - uses: aws-actions/configure-aws-credentials@v4
    with:
      role-to-assume: arn:aws:iam::222222222222:role/github-actions-deploy
      aws-region: us-east-1
      role-chaining: true
```

Role chaining caps the `sts:AssumeRole` session at one hour regardless of the target role's `max_session_duration`, so leave the second step's `role-duration-seconds` at the action default (3600).

## Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `name_prefix` | `string` | `"devsecops-baseline"` | Prefix applied to resource names when explicit names are not set (3-32 lowercase alphanumeric/hyphen chars). |
| `github_repository` | `string` | (required) | Single GitHub repository in exact `owner/repo` format allowed to assume the role. Wildcards are forbidden. |
| `allowed_sub_suffixes` | `list(string)` | `["ref:refs/heads/main"]` | Subject suffixes appended after `repo:<owner>/<repo>:` (`ref:refs/heads/...`, `ref:refs/tags/...`, `environment:...`, `pull_request`, or `*`). |
| `allow_wildcard_subjects` | `bool` | `false` | Explicit opt-in required for `*`/`?` wildcard characters in `allowed_sub_suffixes`. Wildcards stay scoped to the single configured repository. |
| `create_oidc_provider` | `bool` | `true` | Create the account-level GitHub Actions OIDC provider. Set to `false` with `existing_oidc_provider_arn` to reuse one. |
| `existing_oidc_provider_arn` | `string` | `null` | Existing GitHub Actions OIDC provider ARN. Required when `create_oidc_provider` is `false`. |
| `thumbprint_list` | `list(string)` | `["6938fd4d98bab03faadb97b34396831e3780aea1", "1c58a3a8518e8759bf075b76b750d4f2df264fcd"]` | SHA-1 root CA thumbprints for `token.actions.githubusercontent.com`. |
| `role_name` | `string` | `null` | Optional explicit IAM role name. Defaults to `<name_prefix>-github-actions-oidc`. |
| `max_session_duration` | `number` | `3600` | Maximum assumed-role session duration in seconds (3600-43200). |
| `permissions_boundary_arn` | `string` | `null` | Optional IAM permissions boundary policy ARN for the role. |
| `managed_policy_arns` | `set(string)` | `[]` | IAM managed policy ARNs attached to the role. Empty by default for least privilege. |
| `tags` | `map(string)` | `{}` | Tags applied to all taggable resources created by this module. |

## Outputs

| Name | Description |
| --- | --- |
| `oidc_provider_arn` | ARN of the GitHub Actions IAM OIDC identity provider (created or reused). |
| `role_arn` | ARN of the repository-scoped IAM role for GitHub Actions. |
| `role_name` | Name of the repository-scoped IAM role for GitHub Actions. |
| `allowed_subjects` | List of GitHub OIDC `sub` claim values permitted to assume the role. |

## Verification

Runs offline with no AWS credentials:

```bash
tofu fmt -check -recursive
tofu init -backend=false && tofu validate
tofu test
```

`tests/github_oidc.tftest.hcl` plans against a mocked AWS provider, asserting happy-path outputs and `expect_failures` for account-wide and org-wide repository wildcards, wildcard subjects without the explicit opt-in, malformed subject suffixes, out-of-range session durations, and invalid permissions boundary ARNs.
