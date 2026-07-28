# Prod. Here to show the shape of the separation. Not deployed, and it would
# need the private subnet and TLS work in the README before it deserved the
# name.

aws_region   = "eu-west-2"
project_name = "aws-terraform-task"
environment  = "prod"

# Deliberately not overlapping dev, so the two could be peered later.
vpc_cidr      = "10.1.0.0/16"
instance_type = "t3.small"

# Not open to the internet. Swap in the real office or VPN range.
# 203.0.113.0/24 is a documentation range, it is a placeholder.
allowed_http_cidr = "203.0.113.0/24"
