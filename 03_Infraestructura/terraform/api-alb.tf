# EFT - Integracion API Gateway con ALB de EKS

variable "alb_dns_name" {
  description = "DNS del ALB creado por Kubernetes"
  type        = string
  default     = ""
}

locals {
  product_routes = {
    products_get = {
      resource_id = aws_api_gateway_resource.products.id
      method      = "GET"
      path        = "/api/products"
      has_id      = false
    }

    products_post = {
      resource_id = aws_api_gateway_resource.products.id
      method      = "POST"
      path        = "/api/products"
      has_id      = false
    }

    product_get = {
      resource_id = aws_api_gateway_resource.product_id.id
      method      = "GET"
      path        = "/api/products/{id}"
      has_id      = true
    }

    product_put = {
      resource_id = aws_api_gateway_resource.product_id.id
      method      = "PUT"
      path        = "/api/products/{id}"
      has_id      = true
    }

    product_delete = {
      resource_id = aws_api_gateway_resource.product_id.id
      method      = "DELETE"
      path        = "/api/products/{id}"
      has_id      = true
    }
  }

  active_product_routes = var.alb_dns_name != "" ? local.product_routes : {}
}

# Metodos HTTP para productos

resource "aws_api_gateway_method" "products" {
  for_each = local.active_product_routes

  rest_api_id   = aws_api_gateway_rest_api.cleanmarket.id
  resource_id   = each.value.resource_id
  http_method   = each.value.method
  authorization = "NONE"

  request_parameters = each.value.has_id ? {
    "method.request.path.id" = true
  } : {}
}

# Integraciones HTTP Proxy hacia ALB

resource "aws_api_gateway_integration" "products" {
  for_each = local.active_product_routes

  rest_api_id             = aws_api_gateway_rest_api.cleanmarket.id
  resource_id             = each.value.resource_id
  http_method             = aws_api_gateway_method.products[each.key].http_method
  integration_http_method = each.value.method

  type = "HTTP_PROXY"
  uri  = "http://${var.alb_dns_name}${each.value.path}"

  request_parameters = each.value.has_id ? {
    "integration.request.path.id" = "method.request.path.id"
  } : {}
}
