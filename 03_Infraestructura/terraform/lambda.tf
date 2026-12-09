locals {
  lab_lambda_role_arn = "arn:aws:iam::${var.aws_account_id}:role/LabRole"
}
resource "aws_lambda_function" "cart" {
  function_name                  = "${var.project_name}-procesar-carrito"
  role                           = local.lab_lambda_role_arn
  runtime                        = "nodejs22.x"
  handler                        = "index.handler"
  filename                       = "${path.module}/../lambda-packages/procesar-carrito.zip"
  source_code_hash               = filebase64sha256("${path.module}/../lambda-packages/procesar-carrito.zip")
  memory_size                    = 256
  timeout                        = 30
  reserved_concurrent_executions = 5
  environment {
    variables = {
      TABLE_NAME = aws_dynamodb_table.cart.name
    }
  }
  depends_on = [aws_cloudwatch_log_group.lambda]
}

resource "aws_lambda_function" "create_order" {
  function_name                  = "${var.project_name}-crear-orden"
  role                           = local.lab_lambda_role_arn
  runtime                        = "nodejs22.x"
  handler                        = "index.handler"
  filename                       = "${path.module}/../lambda-packages/crear-orden.zip"
  source_code_hash               = filebase64sha256("${path.module}/../lambda-packages/crear-orden.zip")
  memory_size                    = 256
  timeout                        = 30
  reserved_concurrent_executions = 5
  environment {
    variables = {
      TABLE_NAME = aws_dynamodb_table.cart.name
      QUEUE_URL  = aws_sqs_queue.orders.url
    }
  }
  depends_on = [aws_cloudwatch_log_group.lambda]
}

resource "aws_lambda_function" "process_order" {
  function_name                  = "${var.project_name}-procesar-orden"
  role                           = local.lab_lambda_role_arn
  runtime                        = "nodejs22.x"
  handler                        = "index.handler"
  filename                       = "${path.module}/../lambda-packages/procesar-orden.zip"
  source_code_hash               = filebase64sha256("${path.module}/../lambda-packages/procesar-orden.zip")
  memory_size                    = 256
  timeout                        = 60
  reserved_concurrent_executions = 5
  environment {
    variables = {
      TABLE_NAME = aws_dynamodb_table.cart.name
      DB_HOST    = aws_db_instance.mysql.address
      DB_USER    = aws_db_instance.mysql.username
      DB_PASS    = var.db_password
      DB_NAME    = aws_db_instance.mysql.db_name
      DB_PORT    = "3306"
    }
  }
  vpc_config {
    subnet_ids         = [aws_subnet.app_1a.id, aws_subnet.app_1b.id]
    security_group_ids = [aws_security_group.lambda.id]
  }
  depends_on = [aws_cloudwatch_log_group.lambda, aws_vpc_security_group_egress_rule.lambda_to_rds, aws_vpc_security_group_ingress_rule.rds_from_lambda, aws_vpc_security_group_egress_rule.lambda_to_dynamodb, aws_route_table_association.app_1a, aws_route_table_association.app_1b]
}

resource "aws_lambda_event_source_mapping" "orders" {
  event_source_arn = aws_sqs_queue.orders.arn
  function_name    = aws_lambda_function.process_order.arn
  batch_size       = 1
  enabled          = var.enable_order_processing
  scaling_config {
    maximum_concurrency = 2
  }
}
