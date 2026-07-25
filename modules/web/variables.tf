variable "project_name" {
  description = "Project name, used as a prefix for resource names."
  type        = string
}

variable "vpc_id" {
  description = "ID of the VPC to deploy into."
  type        = string
}

variable "public_subnet_ids" {
  description = "Public subnet IDs for the ALB (and, in this demo, the instance)."
  type        = list(string)
}

variable "instance_type" {
  description = "EC2 instance type."
  type        = string
}

variable "allowed_http_cidr" {
  description = "CIDR permitted to reach the ALB on port 80."
  type        = string
}
