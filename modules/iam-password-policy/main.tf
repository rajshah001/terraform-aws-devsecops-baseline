# ------------------------------------------------------------------------------
# IAM Account Password Policy (CIS AWS Foundations Benchmark password controls)
# ------------------------------------------------------------------------------

resource "aws_iam_account_password_policy" "this" {
  minimum_password_length        = var.minimum_password_length
  require_symbols                = var.require_symbols
  require_numbers                = var.require_numbers
  require_uppercase_characters   = var.require_uppercase_characters
  require_lowercase_characters   = var.require_lowercase_characters
  allow_users_to_change_password = var.allow_users_to_change_password
  hard_expiry                    = var.hard_expiry
  max_password_age               = var.expire_passwords ? var.max_password_age : 0
  password_reuse_prevention      = var.password_reuse_prevention
}
