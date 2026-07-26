output "invoke_url" {
  description = "Full public URL to invoke the time function (GET /time)."
  # The $default stage's invoke_url carries a trailing slash, so trim it before
  # appending the route or the URL comes out with a doubled separator.
  value = "${trimsuffix(aws_apigatewayv2_stage.default.invoke_url, "/")}/time"
}

output "function_name" {
  description = "Name of the Lambda function."
  value       = aws_lambda_function.time.function_name
}
