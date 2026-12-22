module "aws_config" {
  count = var.enable_aws_config ? 1 : 0

  source = "./modules/aws-config"

  name_prefix                   = var.name_prefix
  bucket_name                   = var.config_bucket_name
  bucket_force_destroy          = var.config_bucket_force_destroy
  s3_key_prefix                 = var.config_s3_key_prefix
  log_retention_days            = var.config_log_retention_days
  kms_key_arn                   = var.config_kms_key_arn
  kms_deletion_window_in_days   = var.kms_deletion_window_in_days
  include_global_resource_types = var.config_include_global_resource_types
  recording_frequency           = var.config_recording_frequency
  delivery_frequency            = var.config_delivery_frequency
  tags                          = var.tags
}

module "security_baseline" {
  count = var.enable_security_baseline ? 1 : 0

  source = "./modules/security-baseline"

  name_prefix                            = var.name_prefix
  enable_s3_account_public_access_block  = var.enable_s3_account_public_access_block
  enable_ebs_encryption_by_default       = var.enable_ebs_encryption_by_default
  ebs_default_kms_key_arn                = var.ebs_default_kms_key_arn
  enable_vpc_flow_logs                   = var.enable_vpc_flow_logs
  vpc_ids                                = var.vpc_ids
  flow_log_group_name                    = var.flow_log_group_name
  flow_log_retention_days                = var.flow_log_retention_days
  flow_log_traffic_type                  = var.flow_log_traffic_type
  flow_logs_kms_key_arn                  = var.flow_logs_kms_key_arn
  kms_deletion_window_in_days            = var.kms_deletion_window_in_days
  enable_guardduty                       = var.enable_guardduty
  guardduty_finding_publishing_frequency = var.guardduty_finding_publishing_frequency
  enable_security_hub                    = var.enable_security_hub
  tags                                   = var.tags
}

module "ssm_patching" {
  count = var.enable_ssm_patching ? 1 : 0

  source = "./modules/ssm-patching"

  name_prefix           = var.name_prefix
  operating_system      = var.ssm_operating_system
  approve_after_days    = var.ssm_approve_after_days
  schedule              = var.ssm_patch_schedule
  schedule_timezone     = var.ssm_schedule_timezone
  window_duration_hours = var.ssm_window_duration_hours
  window_cutoff_hours   = var.ssm_window_cutoff_hours
  target_tag_key        = var.ssm_target_tag_key
  target_tag_values     = var.ssm_target_tag_values
  patch_group           = var.ssm_patch_group
  patch_operation       = var.ssm_patch_operation
  reboot_option         = var.ssm_reboot_option
  tags                  = var.tags
}

module "github_actions_oidc" {
  count = var.enable_github_actions_oidc ? 1 : 0

  source = "./modules/github-actions-oidc"

  name_prefix                = var.name_prefix
  github_repository          = var.github_repository
  allowed_sub_suffixes       = var.github_allowed_sub_suffixes
  create_oidc_provider       = var.github_create_oidc_provider
  existing_oidc_provider_arn = var.github_existing_oidc_provider_arn
  role_name                  = var.github_role_name
  max_session_duration       = var.github_max_session_duration
  permissions_boundary_arn   = var.github_permissions_boundary_arn
  managed_policy_arns        = var.github_managed_policy_arns
  tags                       = var.tags
}

module "kms" {
  count = var.enable_kms ? 1 : 0

  source = "./modules/kms"

  name_prefix             = var.name_prefix
  alias_suffix            = var.kms_alias_suffix
  key_administrator_arns  = var.kms_key_administrator_arns
  key_user_arns           = var.kms_key_user_arns
  allowed_via_services    = var.kms_allowed_via_services
  rotation_period_in_days = var.kms_rotation_period_in_days
  deletion_window_in_days = var.kms_deletion_window_in_days
  is_enabled              = var.kms_is_enabled
  tags                    = var.tags
}
