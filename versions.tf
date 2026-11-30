terraform {
  required_version = ">= 1.17.2"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.74"
    }
    mongodbatlas = {
      source  = "mongodb/mongodbatlas"
      version = "~> 2.22"
    }
  }

  # Configure your state backend, e.g.:
  # backend "s3" {
  #   bucket       = "my-tf-state"
  #   key          = "atlas-cmk-cross-project/terraform.tfstate"
  #   region       = "eu-central-1"
  #   use_lockfile = true
  # }
}
