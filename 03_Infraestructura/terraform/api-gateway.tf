# =========================================================
# EFT - API GATEWAY REST
# =========================================================

resource "aws_api_gateway_rest_api" "cleanmarket" {
  name        = "${var.project_name}-api"
  description = "API REST arquitectura hibrida CleanMarket EFT"

  endpoint_configuration {
    types = ["REGIONAL"]
  }

  tags = {
    Project = var.project_name
  }
}

# /api

resource "aws_api_gateway_resource" "api" {
  rest_api_id = aws_api_gateway_rest_api.cleanmarket.id
  parent_id   = aws_api_gateway_rest_api.cleanmarket.root_resource_id
  path_part   = "api"
}

# /api/products

resource "aws_api_gateway_resource" "products" {
  rest_api_id = aws_api_gateway_rest_api.cleanmarket.id
  parent_id   = aws_api_gateway_resource.api.id
  path_part   = "products"
}

# /api/products/{id}

resource "aws_api_gateway_resource" "product_id" {
  rest_api_id = aws_api_gateway_rest_api.cleanmarket.id
  parent_id   = aws_api_gateway_resource.products.id
  path_part   = "{id}"
}

# /api/cart

resource "aws_api_gateway_resource" "cart" {
  rest_api_id = aws_api_gateway_rest_api.cleanmarket.id
  parent_id   = aws_api_gateway_resource.api.id
  path_part   = "cart"
}

# /api/cart/{productId}

resource "aws_api_gateway_resource" "cart_product" {
  rest_api_id = aws_api_gateway_rest_api.cleanmarket.id
  parent_id   = aws_api_gateway_resource.cart.id
  path_part   = "{productId}"
}

# /api/orders

resource "aws_api_gateway_resource" "orders" {
  rest_api_id = aws_api_gateway_rest_api.cleanmarket.id
  parent_id   = aws_api_gateway_resource.api.id
  path_part   = "orders"
}

# /api/orders/{orderId}

resource "aws_api_gateway_resource" "order_id" {
  rest_api_id = aws_api_gateway_rest_api.cleanmarket.id
  parent_id   = aws_api_gateway_resource.orders.id
  path_part   = "{orderId}"
}
