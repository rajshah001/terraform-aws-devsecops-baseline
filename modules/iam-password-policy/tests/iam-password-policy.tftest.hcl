mock_provider "aws" {}

run "defaults_meet_cis_controls" {
  command = plan

  assert {
    condition     = aws_iam_account_password_policy.this.minimum_password_length == 14
    error_message = "minimum_password_length must default to 14."
  }

  assert {
    condition     = aws_iam_account_password_policy.this.require_symbols
    error_message = "require_symbols must default to true."
  }

  assert {
    condition     = aws_iam_account_password_policy.this.require_numbers
    error_message = "require_numbers must default to true."
  }

  assert {
    condition     = aws_iam_account_password_policy.this.require_uppercase_characters
    error_message = "require_uppercase_characters must default to true."
  }

  assert {
    condition     = aws_iam_account_password_policy.this.require_lowercase_characters
    error_message = "require_lowercase_characters must default to true."
  }

  assert {
    condition     = aws_iam_account_password_policy.this.allow_users_to_change_password
    error_message = "allow_users_to_change_password must default to true."
  }

  assert {
    condition     = aws_iam_account_password_policy.this.max_password_age == 90
    error_message = "max_password_age must default to 90 days."
  }

  assert {
    condition     = !aws_iam_account_password_policy.this.hard_expiry
    error_message = "hard_expiry must default to false."
  }

  assert {
    condition     = aws_iam_account_password_policy.this.password_reuse_prevention == 24
    error_message = "password_reuse_prevention must default to 24."
  }
}

run "applies_configured_inputs" {
  command = plan

  variables {
    minimum_password_length        = 128
    require_symbols                = false
    require_numbers                = true
    require_uppercase_characters   = false
    require_lowercase_characters   = true
    allow_users_to_change_password = false
    expire_passwords               = true
    hard_expiry                    = true
    max_password_age               = 60
    password_reuse_prevention      = 5
  }

  assert {
    condition     = aws_iam_account_password_policy.this.minimum_password_length == var.minimum_password_length
    error_message = "minimum_password_length must be applied as configured."
  }

  assert {
    condition     = aws_iam_account_password_policy.this.require_symbols == var.require_symbols
    error_message = "require_symbols must be applied as configured."
  }

  assert {
    condition     = aws_iam_account_password_policy.this.require_numbers == var.require_numbers
    error_message = "require_numbers must be applied as configured."
  }

  assert {
    condition     = aws_iam_account_password_policy.this.require_uppercase_characters == var.require_uppercase_characters
    error_message = "require_uppercase_characters must be applied as configured."
  }

  assert {
    condition     = aws_iam_account_password_policy.this.require_lowercase_characters == var.require_lowercase_characters
    error_message = "require_lowercase_characters must be applied as configured."
  }

  assert {
    condition     = aws_iam_account_password_policy.this.allow_users_to_change_password == var.allow_users_to_change_password
    error_message = "allow_users_to_change_password must be applied as configured."
  }

  assert {
    condition     = aws_iam_account_password_policy.this.hard_expiry == var.hard_expiry
    error_message = "hard_expiry must be applied as configured."
  }

  assert {
    condition     = aws_iam_account_password_policy.this.max_password_age == var.max_password_age
    error_message = "max_password_age must be applied as configured when expire_passwords is true."
  }

  assert {
    condition     = aws_iam_account_password_policy.this.password_reuse_prevention == var.password_reuse_prevention
    error_message = "password_reuse_prevention must be applied as configured."
  }

  assert {
    condition = output.password_policy == {
      minimum_password_length        = 128
      require_symbols                = false
      require_numbers                = true
      require_uppercase_characters   = false
      require_lowercase_characters   = true
      allow_users_to_change_password = false
      hard_expiry                    = true
      max_password_age               = 60
      password_reuse_prevention      = 5
    }
    error_message = "The password_policy output must mirror the planned policy."
  }
}

run "disables_expiry_when_expire_passwords_is_false" {
  command = plan

  variables {
    expire_passwords = false
    max_password_age = 1095
  }

  assert {
    condition     = aws_iam_account_password_policy.this.max_password_age == 0
    error_message = "max_password_age must be planned as 0 when expire_passwords is false."
  }
}

run "accepts_minimum_allowed_values" {
  command = plan

  variables {
    minimum_password_length   = 8
    password_reuse_prevention = 1
  }
}

run "rejects_minimum_password_length_below_eight" {
  command = plan

  variables {
    minimum_password_length = 7
  }

  expect_failures = [var.minimum_password_length]
}

run "rejects_password_reuse_prevention_below_one" {
  command = plan

  variables {
    password_reuse_prevention = 0
  }

  expect_failures = [var.password_reuse_prevention]
}

run "rejects_max_password_age_above_ninety_when_passwords_expire" {
  command = plan

  variables {
    max_password_age = 91
  }

  expect_failures = [var.max_password_age]
}

run "rejects_max_password_age_below_one_when_passwords_expire" {
  command = plan

  variables {
    max_password_age = 0
  }

  expect_failures = [var.max_password_age]
}

run "rejects_values_beyond_aws_limits" {
  command = plan

  variables {
    expire_passwords          = false
    max_password_age          = 1096
    minimum_password_length   = 129
    password_reuse_prevention = 25
  }

  expect_failures = [
    var.minimum_password_length,
    var.max_password_age,
    var.password_reuse_prevention,
  ]
}

run "rejects_fractional_values" {
  command = plan

  variables {
    minimum_password_length   = 14.5
    max_password_age          = 90.5
    password_reuse_prevention = 1.5
  }

  expect_failures = [
    var.minimum_password_length,
    var.max_password_age,
    var.password_reuse_prevention,
  ]
}
