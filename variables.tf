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

# t3.micro over t2.micro because in eu-west-2 it is both cheaper, 0.0118 against
# 0.0132 per hour, and has two vCPUs rather than one. It is also current
# generation Nitro, where t2 is the last burstable family that is not.
#
# Worth being precise about the Free Tier rather than assuming it covers this.
# The 12 month allowance is 750 hours of t2.micro in regions that offer t2, and
# only falls back to t3.micro where t2 is unavailable. eu-west-2 offers both, so
# t3.micro may bill rather than be covered. Set this to t2.micro if staying
# inside the Free Tier matters more than the better specification.
#
# t4g.micro is cheaper again at 0.0094, but it is ARM, so it would need an
# arm64 AMI and an arm64 build of anything installed on it.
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
