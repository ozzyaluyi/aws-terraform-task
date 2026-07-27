provider "aws" {
  region = var.aws_region

  # Goes on every taggable resource. Needed for cost allocation later.
  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
      Owner       = "OzzyAluyi"
    }
  }
}
