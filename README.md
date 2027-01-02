# terraform-aws-devsecops-baseline

OpenTofu and Terraform modules that configure a standalone AWS account with a DevSecOps security baseline using pure HCL.

Compatible with **OpenTofu >= 1.6.0** and **Terraform >= 1.6.0** with the `hashicorp/aws` `~> 5.0` provider.

## What This Baseline Does

Every module wired into the root module is opt-in through a boolean toggle. Core hardening modules default to `true`; ongoing cost-incurring detection services (**GuardDuty** and **Security Hub**) default to `false`. `modules/github-oidc-deploy` is not wired into the root module: call it directly, once per AWS account and environment.

| Module | Default | Resources & Controls |
| --- | --- | --- |
| `modules/aws-config` | Enabled (`enable_aws_config = true`) | `aws_config_configuration_recorder` recording all supported resource types, `aws_config_configuration_recorder_status`, `aws_config_delivery_channel`, least-privilege IAM role, and a versioned, KMS-encrypted (key rotation enabled), public-access-blocked S3 bucket with a TLS-enforcing bucket policy scoped to `config.amazonaws.com` and `aws:SourceAccount`. |
| `modules/security-baseline` | Enabled (`enable_security_baseline = true`) | Account-level `aws_s3_account_public_access_block`, regional `aws_ebs_encryption_by_default` (plus optional custom default KMS key), VPC Flow Logs (`aws_flow_log`) delivered into a KMS-encrypted CloudWatch Log Group with a dedicated IAM role, opt-in `aws_guardduty_detector` (`enable_guardduty = false`), and opt-in AWS Security Hub (`enable_security_hub = false`) subscribing only to **AWS Foundational Security Best Practices v1.0.0** (`enable_default_standards = false`, avoiding the deprecated CIS benchmark). |
| `modules/ssm-patching` | Enabled (`enable_ssm_patching = true`) | `aws_ssm_patch_baseline`, `aws_ssm_patch_group`, `aws_ssm_maintenance_window`, tag-based `aws_ssm_maintenance_window_target`, `aws_ssm_maintenance_window_task` invoking `AWS-RunPatchBaseline`, and a least-privilege IAM service role scoped to `AWS-RunPatchBaseline` and instances matching the configured tag key/values. |
| `modules/github-actions-oidc` | Enabled (`enable_github_actions_oidc = true`) | `aws_iam_openid_connect_provider` for `https://token.actions.githubusercontent.com` and a single IAM role whose trust policy restricts `token.actions.githubusercontent.com:aud` to `sts.amazonaws.com` and `token.actions.githubusercontent.com:sub` to one validated `owner/repo` input. Org-wide and account-wide wildcards are rejected by variable validation. |
| `modules/github-oidc-deploy` | Not wired into the root module (call directly, once per AWS account and environment) | Optional `aws_iam_openid_connect_provider` and two IAM roles with exact-match trust policies (`StringEquals` on `token.actions.githubusercontent.com:aud` = `sts.amazonaws.com` and on `sub`). A read-only **plan** role trusts only `repo:<owner>/<repo>:ref:refs/heads/<branch>` subjects for the listed protected branches and defaults to `ReadOnlyAccess`; an **apply** role trusts only `repo:<owner>/<repo>:environment:<apply_environment>` and starts with zero permissions, so writes require a job that references the GitHub Environment. Wildcard repositories, branches, and environments are rejected by variable validation. Both roles accept an optional `permissions_boundary_arn` and a configurable `max_session_duration`. It complements `modules/github-actions-oidc`, whose single role grants the same permissions to every allowed subject, by separating read-only plan credentials from environment-gated apply credentials; the two modules create distinct role names (`<name_prefix>-github-actions-oidc` versus `<name_prefix>-github-oidc-plan` and `<name_prefix>-github-oidc-apply`), and only one of them may own the account-level OIDC provider. |

## What This Baseline Does Not Do

- **Does not provision networking or compute**: VPCs, subnets, route tables, and EC2 instances are assumed to exist or be managed elsewhere. Pass existing `vpc_ids` to attach VPC Flow Logs, and tag EC2 instances with the SSM patch tag to enroll them in patching.
- **Does not configure multi-account AWS Organizations / Control Tower**: Delegated administrators, Organization Trails, Organization Config Aggregators, and SCPs are out of scope. `examples/multi-account-oidc/` only creates GitHub Actions OIDC deploy roles in accounts that already exist.
- **Does not attach permissions to the GitHub Actions OIDC role by default**: `github_managed_policy_arns` defaults to `[]` so the role starts with zero permissions until you explicitly grant least-privilege policies (and an optional permissions boundary).
- **Does not enable CloudTrail, IAM Identity Center, or KMS key policies for external workloads**: Pair this baseline with your account's logging and identity modules as needed.
- **Does not automatically reboot EC2 instances during patching**: `ssm_reboot_option` defaults to `"NoReboot"` so maintenance windows do not cause surprise downtime until you opt into `"RebootIfNeeded"`.

## Repository Layout

```text
.
├── main.tf
├── outputs.tf
├── providers.tf
├── variables.tf
├── versions.tf
├── examples/
│   ├── basic-account/
│   └── multi-account-oidc/
├── modules/
│   ├── aws-config/
│   ├── github-actions-oidc/
│   ├── github-oidc-deploy/
│   │   └── tests/
│   ├── security-baseline/
│   └── ssm-patching/
├── scripts/
│   └── validate.sh
└── .github/
    └── workflows/
        └── ci.yml
```

## Usage

### Root Module Example

See [`examples/basic-account/`](examples/basic-account/) for a complete runnable configuration.

```hcl
module "devsecops_baseline" {
  source = "git::https://github.com/rajshah001/terraform-aws-devsecops-baseline.git?ref=v1.0.0"

  aws_region  = "us-east-1"
  name_prefix = "acme-prod"

  # Core baseline modules (default: true)
  enable_aws_config          = true
  enable_security_baseline   = true
  enable_ssm_patching        = true
  enable_github_actions_oidc = true

  # Cost-incurring detection services (default: false)
  enable_guardduty    = false
  enable_security_hub = false

  # Attach VPC Flow Logs to existing VPCs in the target region
  vpc_ids = ["vpc-0123456789abcdef0"]

  # Strictly scoped to a single owner/repo (wildcards are rejected)
  github_repository           = "example-org/example-infrastructure"
  github_allowed_sub_suffixes = ["ref:refs/heads/main"]

  tags = {
    Environment = "production"
    ManagedBy   = "opentofu"
    Baseline    = "devsecops"
  }
}
```

### Using Individual Submodules

Each module under `modules/` can also be called independently (for example, `source = "git::https://github.com/rajshah001/terraform-aws-devsecops-baseline.git//modules/github-actions-oidc?ref=v1.0.0"`).

### Multi-Account GitHub Actions OIDC Deploy Roles

See [`examples/multi-account-oidc/`](examples/multi-account-oidc/) for a complete runnable configuration. It defines one aliased `aws` provider per AWS account (`aws.dev`, `aws.staging`, `aws.prod`) and calls `modules/github-oidc-deploy` in each, so the same repository obtains separate plan and apply roles per account and no credential issued in one account is valid in another. Each account gets its own OIDC provider, a distinct `name_prefix`, its own `apply_environment` GitHub Environment, and managed policies scoped to that environment. Production additionally sets `permissions_boundary_arn`.

```hcl
module "prod_deploy" {
  source = "git::https://github.com/rajshah001/terraform-aws-devsecops-baseline.git//modules/github-oidc-deploy?ref=v1.0.0"

  providers = {
    aws = aws.prod
  }

  name_prefix              = "acme-prod"
  github_repository        = "example-org/example-infrastructure"
  apply_environment        = "production"
  permissions_boundary_arn = "arn:aws:iam::333333333333:policy/terraform-deploy-boundary"

  plan_managed_policy_arns  = ["arn:aws:iam::333333333333:policy/terraform-plan-readonly"]
  apply_managed_policy_arns = ["arn:aws:iam::333333333333:policy/terraform-apply-prod"]
}
```

The example assumes the three AWS accounts already exist and that the operator can assume a deployment role in each; it does not create accounts or configure AWS Organizations. Protect each `apply_environment` in GitHub with required reviewers or a wait timer, because any job that references the Environment can request the apply role.

## Module Ownership & Scope Notes

When deploying this baseline across more than one region in the same AWS account, separate account-level singletons from regional resources:

- **Account-level singletons (enable in only one primary region/stack per AWS account)**:
  - **S3 Account Public Access Block** (`enable_s3_account_public_access_block`): Set to `false` in secondary regions.
  - **AWS Config global IAM recording** (`config_include_global_resource_types`): Set to `true` in one primary region and `false` in all other regions to avoid duplicate global IAM configuration items and extra AWS Config charges.
  - **GitHub Actions OIDC identity provider** (`github_create_oidc_provider`): AWS allows only one OIDC provider per `token.actions.githubusercontent.com` URL per account. In secondary stacks or additional repo roles, set `github_create_oidc_provider = false` and pass `github_existing_oidc_provider_arn`.
- **Regional services (deploy per active AWS region)**:
  - **AWS Config recorder and delivery channel**: Must be enabled in each region where you want resource tracking.
  - **EBS encryption by default**: Enforced per region.
  - **VPC Flow Logs**: Attached per VPC in the target region. When `vpc_ids` is empty, no Flow Log, CloudWatch Log Group, KMS key, or Flow Logs IAM role is created.
  - **GuardDuty**: Must be enabled in every region you operate in (and ideally all enabled regions to detect unauthorized activity in unused regions).
  - **Security Hub**: Must be enabled per region. This module sets `enable_default_standards = false` and explicitly subscribes only to `aws-foundational-security-best-practices/v/1.0.0`. Security Hub controls require AWS Config to be enabled in the same region.
  - **SSM Patch Manager**: Patch baselines, maintenance windows, and tag targets are regional. Ensure target EC2 instances run the SSM Agent and have an instance profile with `AmazonSSMManagedInstanceCore`.

## Root Module Variables

### Common & Module Toggle Variables

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `aws_region` | `string` | `null` | AWS region for regional baseline resources. When `null`, resolved from `AWS_REGION` or the active AWS profile. |
| `name_prefix` | `string` | `"devsecops-baseline"` | Prefix applied to resource names across enabled modules (3-32 lowercase alphanumeric/hyphen chars). |
| `kms_deletion_window_in_days` | `number` | `30` | Waiting period in days (7-30) before module-managed KMS keys are deleted. |
| `tags` | `map(string)` | `{"ManagedBy":"terraform","Baseline":"devsecops"}` | Common tags applied to every taggable resource created by enabled modules. |
| `enable_aws_config` | `bool` | `true` | Enable the `aws-config` module. |
| `enable_security_baseline` | `bool` | `true` | Enable the `security-baseline` module. |
| `enable_guardduty` | `bool` | `false` | Opt-in toggle for AWS GuardDuty inside `security-baseline` (incurs AWS charges). |
| `enable_security_hub` | `bool` | `false` | Opt-in toggle for AWS Security Hub (AWS Foundational Security Best Practices) inside `security-baseline` (incurs AWS charges). |
| `enable_ssm_patching` | `bool` | `true` | Enable the `ssm-patching` module. |
| `enable_github_actions_oidc` | `bool` | `true` | Enable the `github-actions-oidc` module. |

### AWS Config Variables

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `config_bucket_name` | `string` | `null` | Optional explicit S3 bucket name for AWS Config delivery. Defaults to `<name_prefix>-aws-config-<account_id>-<region>`. |
| `config_bucket_force_destroy` | `bool` | `false` | Allow deleting a non-empty AWS Config S3 bucket on destroy. Keep `false` in production. |
| `config_s3_key_prefix` | `string` | `null` | Optional S3 key prefix for AWS Config delivery objects. |
| `config_log_retention_days` | `number` | `365` | Days (30-3650) to retain AWS Config delivery objects and noncurrent versions in S3. |
| `config_kms_key_arn` | `string` | `null` | Optional existing KMS key ARN for AWS Config encryption. Creates a customer-managed KMS key when `null`. |
| `config_include_global_resource_types` | `bool` | `true` | Record global IAM resources in this region. Set `true` in only one primary region per account. |
| `config_recording_frequency` | `string` | `"CONTINUOUS"` | AWS Config recording frequency (`CONTINUOUS` or `DAILY`). |
| `config_delivery_frequency` | `string` | `"TwentyFour_Hours"` | Snapshot delivery frequency (`One_Hour`, `Three_Hours`, `Six_Hours`, `Twelve_Hours`, or `TwentyFour_Hours`). |

### Security Baseline Variables

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `enable_s3_account_public_access_block` | `bool` | `true` | Enable account-level S3 Block Public Access. |
| `enable_ebs_encryption_by_default` | `bool` | `true` | Enable regional EBS encryption by default. |
| `ebs_default_kms_key_arn` | `string` | `null` | Optional custom KMS key ARN for regional default EBS encryption. |
| `enable_vpc_flow_logs` | `bool` | `true` | Enable VPC Flow Logs into a KMS-encrypted CloudWatch Log Group for every VPC in `vpc_ids`. |
| `vpc_ids` | `set(string)` | `[]` | Set of VPC IDs in the target region to attach VPC Flow Logs to. |
| `flow_log_group_name` | `string` | `"/aws/vpc/flow-logs"` | CloudWatch Log Group name for VPC Flow Logs. |
| `flow_log_retention_days` | `number` | `365` | CloudWatch Logs retention period in days for VPC Flow Logs. |
| `flow_log_traffic_type` | `string` | `"ALL"` | Traffic type to capture (`ACCEPT`, `REJECT`, or `ALL`). |
| `flow_logs_kms_key_arn` | `string` | `null` | Optional existing KMS key ARN for VPC Flow Logs encryption. Creates a customer-managed KMS key when `null`. |
| `guardduty_finding_publishing_frequency` | `string` | `"FIFTEEN_MINUTES"` | GuardDuty finding publishing frequency (`FIFTEEN_MINUTES`, `ONE_HOUR`, or `SIX_HOURS`). |

### SSM Patching Variables

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `ssm_operating_system` | `string` | `"AMAZON_LINUX_2023"` | Operating system targeted by the SSM patch baseline. |
| `ssm_approve_after_days` | `number` | `7` | Days (0-360) after patch release before SSM automatically approves matching patches. |
| `ssm_patch_schedule` | `string` | `"cron(0 3 ? * SUN *)"` | AWS `cron(...)` or `rate(...)` schedule expression for the maintenance window. |
| `ssm_schedule_timezone` | `string` | `"UTC"` | IANA timezone identifier for the maintenance window schedule. |
| `ssm_window_duration_hours` | `number` | `3` | Maintenance window duration in hours (1-24). |
| `ssm_window_cutoff_hours` | `number` | `1` | Cutoff in hours before window end (0-23, strictly less than `ssm_window_duration_hours`). |
| `ssm_target_tag_key` | `string` | `"Patch Group"` | EC2 tag key selecting instances for automated patching and IAM `SendCommand` scoping. |
| `ssm_target_tag_values` | `list(string)` | `["devsecops-baseline"]` | EC2 tag values matching `ssm_target_tag_key` for automated patching. |
| `ssm_patch_group` | `string` | `"devsecops-baseline"` | SSM patch group registered to the patch baseline. |
| `ssm_patch_operation` | `string` | `"Install"` | `AWS-RunPatchBaseline` `Operation` parameter (`Scan` or `Install`). |
| `ssm_reboot_option` | `string` | `"NoReboot"` | `AWS-RunPatchBaseline` `RebootOption` parameter (`NoReboot` or `RebootIfNeeded`). |

### GitHub Actions OIDC Variables

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `github_repository` | `string` | `null` | Single GitHub repository in exact `owner/repo` format allowed to assume the OIDC role. Required when `enable_github_actions_oidc` is `true`; wildcards are rejected. |
| `github_allowed_sub_suffixes` | `list(string)` | `["ref:refs/heads/main"]` | Subject claim suffixes appended after `repo:<owner>/<repo>:`. |
| `github_create_oidc_provider` | `bool` | `true` | Create the account-level OIDC provider for `token.actions.githubusercontent.com`. |
| `github_existing_oidc_provider_arn` | `string` | `null` | Existing OIDC provider ARN required when `github_create_oidc_provider` is `false`. |
| `github_role_name` | `string` | `null` | Optional explicit IAM role name. Defaults to `<name_prefix>-github-actions-oidc`. |
| `github_max_session_duration` | `number` | `3600` | Maximum session duration in seconds (3600-43200). |
| `github_permissions_boundary_arn` | `string` | `null` | Optional IAM permissions boundary policy ARN for the OIDC role. |
| `github_managed_policy_arns` | `set(string)` | `[]` | Optional set of IAM managed policy ARNs attached to the OIDC role. |

## Local Verification

All verification commands run offline against static HCL without AWS credentials or cloud calls.

### 1. Format Check

```bash
tofu fmt -check -recursive
```

### 2. Init & Validate All Configurations

`scripts/validate.sh` runs `tofu init -backend=false -input=false` and `tofu validate` across the root module, every module under `modules/*`, and every example under `examples/*`, using a `TF_PLUGIN_CACHE_DIR` outside the repository and removing all `.terraform` directories and lock files on exit:

```bash
./scripts/validate.sh
```

Observed output:

```text
==> Validating .
Success! The configuration is valid.
==> Validating modules/aws-config
Success! The configuration is valid.
==> Validating modules/github-actions-oidc
Success! The configuration is valid.
==> Validating modules/github-oidc-deploy
Success! The configuration is valid.
==> Validating modules/security-baseline
Success! The configuration is valid.
==> Validating modules/ssm-patching
Success! The configuration is valid.
==> Validating examples/basic-account
Success! The configuration is valid.
==> Validating examples/multi-account-oidc
Success! The configuration is valid.
All 8 configurations validated successfully.
```

To run with `terraform` instead of `tofu`:

```bash
TF_BIN=terraform ./scripts/validate.sh
```

### 3. Offline Module Tests

`modules/github-oidc-deploy` ships mock-provider tests that need no AWS credentials. They assert the exact trust policies each role emits and that wildcard repositories, branches, and environments fail variable validation:

```bash
tofu -chdir=modules/github-oidc-deploy init -backend=false
tofu -chdir=modules/github-oidc-deploy test
rm -rf modules/github-oidc-deploy/.terraform modules/github-oidc-deploy/.terraform.lock.hcl
```

The last line removes the `.terraform` directory and lock file that `init` creates, restoring a clean working tree.

Observed output:

```text
Success! 25 passed, 0 failed.
```

### 4. Static Misconfiguration Scan (Trivy)

```bash
trivy fs --scanners misconfig --severity HIGH,CRITICAL --exit-code 1 .
```

Observed output:

```text
Report Summary

┌─────────────────────────────┬───────────┬───────────────────┐
│           Target            │   Type    │ Misconfigurations │
├─────────────────────────────┼───────────┼───────────────────┤
│ examples/basic-account      │ terraform │         0         │
├─────────────────────────────┼───────────┼───────────────────┤
│ examples/multi-account-oidc │ terraform │         0         │
├─────────────────────────────┼───────────┼───────────────────┤
│ modules/aws-config/main.tf  │ terraform │         0         │
└─────────────────────────────┴───────────┴───────────────────┘
```

### 5. Working Tree Hygiene

```bash
git status --porcelain
git diff --check
```

## License

Apache License 2.0. See [LICENSE](LICENSE).
