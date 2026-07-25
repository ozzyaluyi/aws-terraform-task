output "invoke_url" {
  description = "Full public URL to invoke the time function (GET /time)."
  value       = "${aws_apigatewayv2_stage.default.invoke_url}/time"
}

output "function_name" {
  description = "Name of the Lambda function."
  value       = aws_lambda_function.time.function_name
}
