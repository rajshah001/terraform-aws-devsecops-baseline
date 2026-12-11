module "devsecops_baseline" {
  source = "../.."

  aws_region  = var.aws_region
  name_prefix = var.name_prefix
  tags        = var.tags

  # Core baseline modules (enabled by default)
  enable_aws_config          = true
  enable_security_baseline   = true
  enable_ssm_patching        = true
  enable_github_actions_oidc = true

  # Cost-incurring security services (opt-in, default false)
  enable_guardduty    = var.enable_guardduty
  enable_security_hub = var.enable_security_hub

  # AWS Config settings
  config_log_retention_days            = 365
  config_include_global_resource_types = true
  config_recording_frequency           = "CONTINUOUS"
  config_delivery_frequency            = "TwentyFour_Hours"

  # Security Baseline settings
  vpc_ids                 = var.vpc_ids
  flow_log_group_name     = "/aws/vpc/flow-logs"
  flow_log_retention_days = 365
  flow_log_traffic_type   = "ALL"

  # SSM Patching settings
  ssm_operating_system   = "AMAZON_LINUX_2023"
  ssm_approve_after_days = 7
  ssm_patch_schedule     = "cron(0 3 ? * SUN *)"
  ssm_target_tag_key     = "Patch Group"
  ssm_target_tag_values  = ["prod-linux"]
  ssm_patch_group        = "prod-linux"
  ssm_patch_operation    = "Install"
  ssm_reboot_option      = "NoReboot"

  # GitHub Actions OIDC settings (strictly scoped to one owner/repo)
  github_repository           = var.github_repository
  github_allowed_sub_suffixes = ["ref:refs/heads/main"]
}
