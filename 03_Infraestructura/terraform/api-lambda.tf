# EFT - Integraciones API Gateway con Lambda

locals {
  lambda_routes = {
    cart_get = {
      resource_id = aws_api_gateway_resource.cart.id
      method      = "GET"
      path        = "/api/cart"
      function    = aws_lambda_function.cart
    }

    cart_post = {
      resource_id = aws_api_gateway_resource.cart.id
      method      = "POST"
      path        = "/api/cart"
      function    = aws_lambda_function.cart
    }

    cart_delete = {
      resource_id = aws_api_gateway_resource.cart_product.id
      method      = "DELETE"
      path        = "/api/cart/*"
      function    = aws_lambda_function.cart
    }

    orders_post = {
      resource_id = aws_api_gateway_resource.orders.id
      method      = "POST"
      path        = "/api/orders"
      function    = aws_lambda_function.create_order
    }

    orders_get = {
      resource_id = aws_api_gateway_resource.order_id.id
      method      = "GET"
      path        = "/api/orders/*"
      function    = aws_lambda_function.create_order
    }
  }
}

# Metodos HTTP

resource "aws_api_gateway_method" "lambda" {
  for_each = local.lambda_routes

  rest_api_id   = aws_api_gateway_rest_api.cleanmarket.id
  resource_id   = each.value.resource_id
  http_method   = each.value.method
  authorization = "NONE"
}

# Integraciones Lambda Proxy

resource "aws_api_gateway_integration" "lambda" {
  for_each = local.lambda_routes

  rest_api_id             = aws_api_gateway_rest_api.cleanmarket.id
  resource_id             = each.value.resource_id
  http_method             = aws_api_gateway_method.lambda[each.key].http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = each.value.function.invoke_arn
}

# Permisos para invocar las funciones Lambda

resource "aws_lambda_permission" "api_gateway" {
  for_each = local.lambda_routes

  statement_id  = "AllowAPIGateway-${each.key}"
  action        = "lambda:InvokeFunction"
  function_name = each.value.function.function_name
  principal     = "apigateway.amazonaws.com"

  source_arn = "${aws_api_gateway_rest_api.cleanmarket.execution_arn}/prod/${each.value.method}${each.value.path}"
}
