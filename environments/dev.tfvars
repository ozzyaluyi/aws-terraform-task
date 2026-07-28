# Dev. This is the one that gets deployed.

aws_region   = "eu-west-2"
project_name = "aws-terraform-task"
environment  = "dev"

vpc_cidr      = "10.0.0.0/16"
instance_type = "t3.micro"

# Open, because it is a public demo endpoint.
allowed_http_cidr = "0.0.0.0/0"
