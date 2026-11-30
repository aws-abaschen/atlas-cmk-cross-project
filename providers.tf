# Atlas credentials come from the environment:
# MONGODB_ATLAS_CLIENT_ID / MONGODB_ATLAS_CLIENT_SECRET (service account)
# or MONGODB_ATLAS_PUBLIC_KEY / MONGODB_ATLAS_PRIVATE_KEY (API key).
provider "mongodbatlas" {}

provider "aws" {
  alias  = "a"
  region = var.aws_region

  assume_role {
    role_arn = "arn:aws:iam::${var.account_a_id}:role/${var.deploy_role_name}"
  }

  default_tags {
    tags = var.tags
  }
}

provider "aws" {
  alias  = "b"
  region = var.aws_region

  assume_role {
    role_arn = "arn:aws:iam::${var.account_b_id}:role/${var.deploy_role_name}"
  }

  default_tags {
    tags = var.tags
  }
}
