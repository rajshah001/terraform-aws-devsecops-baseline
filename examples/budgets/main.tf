module "budgets" {
  source = "../../modules/budgets"

  name_prefix       = var.name_prefix
  monthly_limit     = var.monthly_limit
  currency          = var.currency
  warning_threshold = var.warning_threshold
  alert_emails      = var.alert_emails
  tags              = var.tags

  # Opt-in enforcement: attaches a deny-all IAM policy at 100% of the budget
  enable_actions            = var.enable_actions
  action_target_arn         = var.action_target_arn
  action_execution_role_arn = var.action_execution_role_arn
}
