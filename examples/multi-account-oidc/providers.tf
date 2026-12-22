provider "aws" {
  region = var.aws_region
}

provider "aws" {
  alias = "target"

  region = var.aws_region

  assume_role {
    role_arn = "arn:${local.target_partition}:iam::${var.target_account_id}:role/${var.target_assume_role_name}"
  }
}
