resource "aws_cloudwatch_log_group" "lambda" {
  for_each          = toset(["procesar-carrito", "crear-orden", "procesar-orden"])
  name              = "/aws/lambda/${var.project_name}-${each.value}"
  retention_in_days = 7
}
