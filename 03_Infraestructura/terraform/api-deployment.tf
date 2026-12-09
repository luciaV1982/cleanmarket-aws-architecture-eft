# EFT - Publicacion automatizada de API Gateway

resource "aws_api_gateway_deployment" "cleanmarket" {
  rest_api_id = aws_api_gateway_rest_api.cleanmarket.id

  triggers = {
    redeployment = sha1(jsonencode([
      filesha256("${path.module}/api-gateway.tf"),
      filesha256("${path.module}/api-lambda.tf"),
      filesha256("${path.module}/api-cors.tf"),
      filesha256("${path.module}/api-alb.tf"),
      var.alb_dns_name,
      aws_api_gateway_rest_api.cleanmarket.id,
      [for i in aws_api_gateway_integration.lambda : i.id],
      [for i in aws_api_gateway_integration.products : i.id]
    ]))
  }

  depends_on = [
    aws_api_gateway_integration.lambda,
    aws_api_gateway_integration.products,
    aws_api_gateway_integration_response.options,
    aws_api_gateway_gateway_response.cors_errors,
    aws_lambda_permission.api_gateway
  ]

  lifecycle {
    create_before_destroy = true
  }
}

# Stage de produccion

resource "aws_api_gateway_stage" "prod" {
  deployment_id = aws_api_gateway_deployment.cleanmarket.id
  rest_api_id   = aws_api_gateway_rest_api.cleanmarket.id
  stage_name    = "prod"

  tags = {
    Project = var.project_name
  }
}
