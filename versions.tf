terraform {
  # 1.10 is the floor, that's where use_lockfile landed.
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.4"
    }
  }

  # Commented out so you can init locally without creating a bucket first.
  # Bootstrap order is in the README.
  #
  # use_lockfile holds the lock as a .tflock object next to the state, using S3
  # conditional writes. The old dynamodb_table way was deprecated in 1.11.
  #
  # backend "s3" {
  #   bucket       = "aws-terraform-task-tfstate-<unique-suffix>"
  #   key          = "global/terraform.tfstate"
  #   region       = "eu-west-2"
  #   encrypt      = true
  #   use_lockfile = true
  # }
}
