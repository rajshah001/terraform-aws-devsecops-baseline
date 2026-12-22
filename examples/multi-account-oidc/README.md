# Multi-Account GitHub Actions OIDC Example

GitHub Actions reaches a target account through two `sts:AssumeRole` hops instead of trusting GitHub directly in every account:

```text
GitHub Actions --OIDC--> GitHub Actions role (deploy account)
  --sts:AssumeRole--> hop role (deploy account)
  --sts:AssumeRole + ExternalId--> target role (target account)
```

| Resource | Account | Trusts | Permissions |
| --- | --- | --- | --- |
| `module.github_actions_oidc` role | Deploy | One `owner/repo` through GitHub OIDC | None (the module default) |
| `aws_iam_role.hop` | Deploy | The GitHub Actions role | Inline policy: `sts:AssumeRole` on `target_role_arn` only |
| `aws_iam_role.target` | Target | The hop role, when `sts:ExternalId` equals `external_id` | `target_policy_arns` (empty by default) |

## Prerequisites

- Credentials for the **deploy account**, through your usual provider configuration (environment variables, shared config profile, and so on).
- A role named `target_assume_role_name` in the **target account** that those credentials can assume, with permission to create and tag IAM roles and attach policies to them.

## Usage

```bash
tofu init
tofu plan -var='github_repository=example-org/example-infrastructure' \
  -var='target_account_id=222222222222' -var='external_id=deploy-from-acme-prod'
tofu apply
```

The target role is created at exactly `target_role_arn`, so the hop role's single permission cannot drift from the role being managed.

In the workflow, print the `workflow_snippet` output (`tofu output -raw workflow_snippet`) and add it to the job that deploys. The external ID is passed only on the second hop, and role chaining limits the final session to one hour.

Set `create_oidc_provider = false` and `existing_oidc_provider_arn` when the deploy account already has the `token.actions.githubusercontent.com` provider, for example from the root module.

## Variables

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `aws_region` | `string` | `"us-east-1"` | AWS region for both providers. |
| `name_prefix` | `string` | `"acme-prod"` | Prefix for the deploy-account role names. |
| `github_repository` | `string` | `"example-org/example-infrastructure"` | Single repository allowed to start the hop chain. |
| `allowed_sub_suffixes` | `list(string)` | `["ref:refs/heads/main"]` | GitHub OIDC `sub` claim suffixes allowed to assume the GitHub Actions role. |
| `create_oidc_provider` | `bool` | `true` | Create the GitHub Actions OIDC identity provider in the deploy account. |
| `existing_oidc_provider_arn` | `string` | `null` | Existing OIDC provider ARN, required when `create_oidc_provider` is `false`. |
| `target_account_id` | `string` | `"222222222222"` | Target AWS account ID (12 digits). |
| `target_assume_role_name` | `string` | `"OrganizationAccountAccessRole"` | Role in the target account that OpenTofu assumes. |
| `target_role_arn` | `string` | `"arn:aws:iam::222222222222:role/acme-prod-github-deploy"` | ARN of the role created in the target account. Its account must be `target_account_id`. |
| `external_id` | `string` | `"deploy-from-acme-prod"` | External ID the hop role must present (non-empty). |
| `target_policy_arns` | `set(string)` | `[]` | IAM policy ARNs attached to the target role. |
| `tags` | `map(string)` | See `variables.tf`. | Tags applied to every resource. |

## Outputs

| Name | Description |
| --- | --- |
| `github_actions_role_arn` | ARN of the deploy-account role GitHub Actions assumes through OIDC. |
| `hop_role_arn` | ARN of the deploy-account hop role. |
| `target_role_arn` | ARN of the role created in the target account. |
| `workflow_snippet` | GitHub Actions job snippet that walks the hop chain. |
