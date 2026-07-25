output "web_url" {
  description = "Public HTTP endpoint for the EC2-backed web service (via the ALB)."
  value       = "http://${module.web.alb_dns_name}"
}

output "lambda_invoke_url" {
  description = "Public HTTPS endpoint for the serverless (Lambda) function."
  value       = module.serverless.invoke_url
}

output "vpc_id" {
  description = "ID of the VPC."
  value       = module.network.vpc_id
}
