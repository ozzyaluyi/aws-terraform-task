variable "aws_region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "eu-west-2"
}

variable "project_name" {
  description = "Project name, used as a prefix for resource names and tags."
  type        = string
  default     = "aws-terraform-task"
}

variable "environment" {
  description = "Deployment environment (e.g. dev, staging, prod)."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

# t3.micro over t2.micro: cheaper in eu-west-2 (0.0118 vs 0.0132) and two vCPUs
# instead of one.
#
# Careful with the Free Tier though. The 750 hours are for t2.micro in regions
# that offer t2, and eu-west-2 does, so t3.micro may actually bill. Switch to
# t2.micro if free tier matters more than the specs.
#
# t4g.micro is cheaper still at 0.0094 but it's ARM, so it'd need an arm64 AMI.
variable "instance_type" {
  description = "EC2 instance type for the web server."
  type        = string
  default     = "t3.micro"
}

variable "allowed_http_cidr" {
  description = "CIDR range permitted to reach the load balancer on port 80. Defaults to the public internet; restrict this for a real deployment."
  type        = string
  default     = "0.0.0.0/0"
}
