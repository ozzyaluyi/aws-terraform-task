provider "aws" {
  region = var.aws_region

  # Applied to every taggable resource. Consistent tags are what make cost
  # allocation and automated policy checks possible later on.
  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
      Owner       = "OzzyAluyi"
    }
  }
}
