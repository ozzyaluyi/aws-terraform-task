# Staging. Same shape as prod but sized like dev, so it is cheap to leave up
# and still exercises the prod network layout.

aws_region   = "eu-west-2"
project_name = "aws-terraform-task"
environment  = "staging"

# Non overlapping with dev and prod.
vpc_cidr      = "10.2.0.0/16"
instance_type = "t3.micro"

# Not open to the internet. Swap in the real office or VPN range.
# 198.51.100.0/24 is a documentation range, it is a placeholder.
allowed_http_cidr = "198.51.100.0/24"
