terraform {
  # 1.10 is the floor because the S3 backend's native locking (use_lockfile)
  # landed there. Anything older would have to fall back to DynamoDB.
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

  # S3 backend, left commented out so the repo can be initialised locally
  # without first creating a state bucket. The README covers bootstrap order.
  #
  # Locking is use_lockfile, which uses S3 conditional writes to hold a .tflock
  # object beside the state. The older dynamodb_table approach needed a second
  # resource to do the same job and was deprecated in Terraform 1.11.
  #
  # backend "s3" {
  #   bucket       = "aws-terraform-task-tfstate-<unique-suffix>"
  #   key          = "global/terraform.tfstate"
  #   region       = "eu-west-2"
  #   encrypt      = true
  #   use_lockfile = true
  # }
}
