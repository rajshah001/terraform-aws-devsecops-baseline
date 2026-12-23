output "password_policy" {
  description = "Effective IAM account password policy, mirroring the applied aws_iam_account_password_policy attributes."
  value = {
    minimum_password_length        = aws_iam_account_password_policy.this.minimum_password_length
    require_symbols                = aws_iam_account_password_policy.this.require_symbols
    require_numbers                = aws_iam_account_password_policy.this.require_numbers
    require_uppercase_characters   = aws_iam_account_password_policy.this.require_uppercase_characters
    require_lowercase_characters   = aws_iam_account_password_policy.this.require_lowercase_characters
    allow_users_to_change_password = aws_iam_account_password_policy.this.allow_users_to_change_password
    hard_expiry                    = aws_iam_account_password_policy.this.hard_expiry
    max_password_age               = aws_iam_account_password_policy.this.max_password_age
    password_reuse_prevention      = aws_iam_account_password_policy.this.password_reuse_prevention
  }
}
