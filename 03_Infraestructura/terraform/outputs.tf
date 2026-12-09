output "vpc_id" {
  description = "ID de la VPC CleanMarket"
  value       = aws_vpc.main.id
}

output "eks_cluster_name" {
  description = "Nombre del cluster EKS CleanMarket"
  value       = aws_eks_cluster.main.name
}

output "rds_endpoint" {
  description = "Endpoint de RDS MySQL CleanMarket"
  value       = aws_db_instance.mysql.address
}

output "ecr_get_products_url" {
  description = "URL ECR de get-products"
  value       = aws_ecr_repository.get_products.repository_url
}

output "ecr_create_product_url" {
  description = "URL ECR de create-product"
  value       = aws_ecr_repository.create_product.repository_url
}

output "ecr_update_product_url" {
  description = "URL ECR de update-product"
  value       = aws_ecr_repository.update_product.repository_url
}

output "ecr_delete_product_url" {
  description = "URL ECR de delete-product"
  value       = aws_ecr_repository.delete_product.repository_url
}

data "aws_caller_identity" "current" {}

output "aws_account_id" {
  description = "AWS Account ID del laboratorio actual"
  value       = data.aws_caller_identity.current.account_id
}


# =========================================================
# OUTPUTS EFT - SERVERLESS
# =========================================================

output "lambda_security_group_id" {
  description = "ID del Security Group de Lambda"
  value       = aws_security_group.lambda.id
}

output "app_subnet_ids" {
  description = "Subredes privadas APP para Lambda y EKS"
  value = [
    aws_subnet.app_1a.id,
    aws_subnet.app_1b.id
  ]
}

output "dynamodb_vpc_endpoint_id" {
  description = "ID del VPC Endpoint DynamoDB"
  value       = aws_vpc_endpoint.dynamodb.id
}

output "dynamodb_table_name" {
  description = "Nombre de la tabla DynamoDB del carrito"
  value       = aws_dynamodb_table.cart.name
}

output "dynamodb_table_arn" {
  description = "ARN de la tabla DynamoDB"
  value       = aws_dynamodb_table.cart.arn
}

output "sqs_orders_url" {
  description = "URL de la cola principal de ordenes"
  value       = aws_sqs_queue.orders.url
}

output "sqs_orders_arn" {
  description = "ARN de la cola principal"
  value       = aws_sqs_queue.orders.arn
}

output "sqs_dlq_url" {
  description = "URL de la cola de mensajes fallidos"
  value       = aws_sqs_queue.orders_dlq.url
}

# OUTPUTS EFT - LAMBDA

output "lambda_cart_name" {
  value = aws_lambda_function.cart.function_name
}

output "lambda_create_order_name" {
  value = aws_lambda_function.create_order.function_name
}

output "lambda_process_order_name" {
  value = aws_lambda_function.process_order.function_name
}

output "lambda_sqs_trigger_uuid" {
  value = aws_lambda_event_source_mapping.orders.uuid
}

# OUTPUTS EFT - API GATEWAY

output "api_gateway_id" {
  description = "ID de API Gateway"
  value       = aws_api_gateway_rest_api.cleanmarket.id
}

output "api_gateway_url" {
  description = "URL de API Gateway Stage prod"
  value       = aws_api_gateway_stage.prod.invoke_url
}

# OUTPUTS EFT - S3 FRONTEND

output "frontend_bucket_name" {
  description = "Nombre del bucket del frontend CleanMarket"
  value       = local.frontend_bucket_name
}


output "frontend_website_url" {
  description = "Endpoint HTTP de S3 Static Website"
  value       = "http://${local.frontend_bucket_name}.s3-website-${var.region}.amazonaws.com"
}

output "frontend_https_url" {
  description = "Acceso HTTPS directo al objeto index.html"
  value       = "https://${local.frontend_bucket_name}.s3.${var.region}.amazonaws.com/index.html"
}

output "alb_dns_name" {
  description = "DNS del ALB proporcionado despues de crear el Ingress"
  value       = var.alb_dns_name
}
