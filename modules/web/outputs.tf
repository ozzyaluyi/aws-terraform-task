output "alb_dns_name" {
  description = "Public DNS name of the Application Load Balancer."
  value       = aws_lb.this.dns_name
}

output "instance_id" {
  description = "ID of the web EC2 instance."
  value       = aws_instance.web.id
}
