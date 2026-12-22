output "aws_config" {
  description = "Outputs from the aws-config module, or null when enable_aws_config is false."
  value = var.enable_aws_config ? {
    recorder_name         = module.aws_config[0].recorder_name
    delivery_channel_name = module.aws_config[0].delivery_channel_name
    s3_bucket_id          = module.aws_config[0].s3_bucket_id
    s3_bucket_arn         = module.aws_config[0].s3_bucket_arn
    kms_key_arn           = module.aws_config[0].kms_key_arn
    iam_role_arn          = module.aws_config[0].iam_role_arn
  } : null
}

output "security_baseline" {
  description = "Outputs from the security-baseline module, or null when enable_security_baseline is false."
  value = var.enable_security_baseline ? {
    s3_account_public_access_block_id = module.security_baseline[0].s3_account_public_access_block_id
    ebs_encryption_by_default_enabled = module.security_baseline[0].ebs_encryption_by_default_enabled
    flow_log_group_arn                = module.security_baseline[0].flow_log_group_arn
    flow_log_kms_key_arn              = module.security_baseline[0].flow_log_kms_key_arn
    flow_log_iam_role_arn             = module.security_baseline[0].flow_log_iam_role_arn
    flow_log_ids                      = module.security_baseline[0].flow_log_ids
    guardduty_detector_id             = module.security_baseline[0].guardduty_detector_id
    security_hub_arn                  = module.security_baseline[0].security_hub_arn
    security_hub_fsbp_subscription_id = module.security_baseline[0].security_hub_fsbp_subscription_id
  } : null
}

output "ssm_patching" {
  description = "Outputs from the ssm-patching module, or null when enable_ssm_patching is false."
  value = var.enable_ssm_patching ? {
    patch_baseline_id            = module.ssm_patching[0].patch_baseline_id
    patch_baseline_arn           = module.ssm_patching[0].patch_baseline_arn
    patch_group_id               = module.ssm_patching[0].patch_group_id
    maintenance_window_id        = module.ssm_patching[0].maintenance_window_id
    maintenance_window_target_id = module.ssm_patching[0].maintenance_window_target_id
    maintenance_window_task_id   = module.ssm_patching[0].maintenance_window_task_id
    service_role_arn             = module.ssm_patching[0].service_role_arn
  } : null
}

output "github_actions_oidc" {
  description = "Outputs from the github-actions-oidc module, or null when enable_github_actions_oidc is false."
  value = var.enable_github_actions_oidc ? {
    oidc_provider_arn = module.github_actions_oidc[0].oidc_provider_arn
    role_arn          = module.github_actions_oidc[0].role_arn
    role_name         = module.github_actions_oidc[0].role_name
    allowed_subjects  = module.github_actions_oidc[0].allowed_subjects
  } : null
}

output "kms" {
  description = "Outputs from the kms module, or null when enable_kms is false."
  value = var.enable_kms ? {
    key_arn    = module.kms[0].key_arn
    key_id     = module.kms[0].key_id
    alias_name = module.kms[0].alias_name
    alias_arn  = module.kms[0].alias_arn
  } : null
}
