# EC2 running httpd behind an ALB.
#
# Security groups are chained: the ALB takes HTTP from the internet, the
# instance only takes traffic from the ALB's SG. No SSH ingress, no key pair,
# SSM instead.

# Looked up at plan time. A hardcoded AMI ID goes stale and differs per region.
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  # Keep the 2023.* here. Plain "al2023-ami-*" also matches the minimal images,
  # so whichever AWS published last would win, and minimal has no SSM agent.
  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_security_group" "alb" {
  name        = "${var.project_name}-alb-sg"
  description = "Allow inbound HTTP to the load balancer"
  vpc_id      = var.vpc_id

  tags = {
    Name = "${var.project_name}-alb-sg"
  }
}

resource "aws_security_group" "instance" {
  name        = "${var.project_name}-instance-sg"
  description = "Allow inbound HTTP only from the ALB"
  vpc_id      = var.vpc_id

  tags = {
    Name = "${var.project_name}-instance-sg"
  }
}

# Rules are separate resources rather than inline blocks. You can't mix the two
# on one group, and keeping them separate lets the ALB's egress point at the
# instance group without creating a dependency cycle.

resource "aws_vpc_security_group_ingress_rule" "alb_http_in" {
  security_group_id = aws_security_group.alb.id
  description       = "HTTP from the allowed CIDR"
  cidr_ipv4         = var.allowed_http_cidr
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

# The ALB only ever talks to the instance, so scope its egress to that group
# rather than leaving it open.
resource "aws_vpc_security_group_egress_rule" "alb_to_instance" {
  security_group_id            = aws_security_group.alb.id
  description                  = "HTTP to the instance"
  referenced_security_group_id = aws_security_group.instance.id
  from_port                    = 80
  to_port                      = 80
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "instance_http_in" {
  security_group_id            = aws_security_group.instance.id
  description                  = "HTTP from the ALB only"
  referenced_security_group_id = aws_security_group.alb.id
  from_port                    = 80
  to_port                      = 80
  ip_protocol                  = "tcp"
}

# Still open outbound. The instance needs the dnf repos and SSM. Tying this down
# properly means VPC endpoints, which is a production step in the README rather
# than something worth paying for here.
resource "aws_vpc_security_group_egress_rule" "instance_all_out" {
  security_group_id = aws_security_group.instance.id
  description       = "All outbound for package install and SSM"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# Just AmazonSSMManagedInstanceCore, which is what Session Manager needs. This
# is what lets us close port 22 and still get onto the box.

data "aws_iam_policy_document" "instance_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "instance" {
  name               = "${var.project_name}-instance-role"
  assume_role_policy = data.aws_iam_policy_document.instance_assume.json
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.instance.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "instance" {
  name = "${var.project_name}-instance-profile"
  role = aws_iam_role.instance.name
}

resource "aws_instance" "web" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = var.instance_type
  subnet_id              = var.public_subnet_ids[0]
  vpc_security_group_ids = [aws_security_group.instance.id]
  iam_instance_profile   = aws_iam_instance_profile.instance.name

  # IMDSv2 only, so an SSRF bug can't be turned into credential theft.
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  root_block_device {
    encrypted = true
  }

  # t3 defaults to unlimited credits, which bills sustained CPU on top of the
  # hourly rate. standard throttles instead.
  credit_specification {
    cpu_credits = "standard"
  }

  user_data = <<-EOF
    #!/bin/bash
    dnf -y install httpd
    systemctl enable httpd
    systemctl start httpd
    echo "<h1>AWS Infrastructure Task</h1><p>Served from EC2 behind an ALB.</p>" > /var/www/html/index.html
  EOF

  tags = {
    Name = "${var.project_name}-web"
  }
}

resource "aws_lb" "this" {
  name               = "${var.project_name}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = var.public_subnet_ids

  # Bin malformed headers here rather than passing them to the instance.
  drop_invalid_header_fields = true

  tags = {
    Name = "${var.project_name}-alb"
  }
}

resource "aws_lb_target_group" "this" {
  name     = "${var.project_name}-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = var.vpc_id

  health_check {
    path                = "/"
    healthy_threshold   = 2
    unhealthy_threshold = 3
    timeout             = 5
    interval            = 30
    matcher             = "200"
  }

  tags = {
    Name = "${var.project_name}-tg"
  }
}

resource "aws_lb_target_group_attachment" "this" {
  target_group_arn = aws_lb_target_group.this.arn
  target_id        = aws_instance.web.id
  port             = 80
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.this.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.this.arn
  }
}
