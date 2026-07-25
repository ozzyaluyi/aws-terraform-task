terraform {
  required_version = ">= 1.5.0"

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

  # S3 backend with DynamoDB locking, left commented out so the repo can be
  # initialised locally without first creating a state bucket. The README
  # covers the bootstrap order.
  #
  # backend "s3" {
  #   bucket         = "aws-terraform-task-tfstate-<unique-suffix>"
  #   key            = "global/terraform.tfstate"
  #   region         = "eu-west-2"
  #   dynamodb_table = "aws-terraform-task-tf-locks"
  #   encrypt        = true
  # }
}
