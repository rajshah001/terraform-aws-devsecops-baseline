# One aliased provider per AWS account. Each assumes the same deployment
# role name in its own account, so a single CI identity can plan and apply
# dev, staging, and prod in separate state.
provider "aws" {
  alias = "dev"

  region = var.aws_region

  assume_role {
    role_arn = "arn:aws:iam::${var.dev_account_id}:role/${var.deploy_role_name}"
  }
}

provider "aws" {
  alias = "staging"

  region = var.aws_region

  assume_role {
    role_arn = "arn:aws:iam::${var.staging_account_id}:role/${var.deploy_role_name}"
  }
}

provider "aws" {
  alias = "prod"

  region = var.aws_region

  assume_role {
    role_arn = "arn:aws:iam::${var.prod_account_id}:role/${var.deploy_role_name}"
  }
}
