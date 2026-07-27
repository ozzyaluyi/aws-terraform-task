output "invoke_url" {
  description = "Full public URL to invoke the time function (GET /time)."
  # $default's invoke_url already ends in a slash, so trim before appending.
  value = "${trimsuffix(aws_apigatewayv2_stage.default.invoke_url, "/")}/time"
}

output "function_name" {
  description = "Name of the Lambda function."
  value       = aws_lambda_function.time.function_name
}
