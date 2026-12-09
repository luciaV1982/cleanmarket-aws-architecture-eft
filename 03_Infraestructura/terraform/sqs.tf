# =========================================================
# CLEANMARKET EFT - DEAD LETTER QUEUE
# =========================================================

resource "aws_sqs_queue" "orders_dlq" {
  name                      = "${var.project_name}-dlq"
  message_retention_seconds = 1209600
  sqs_managed_sse_enabled   = true

  tags = {
    Name = "${var.project_name}-dlq"
  }
}

# =========================================================
# CLEANMARKET EFT - COLA PRINCIPAL
# =========================================================

resource "aws_sqs_queue" "orders" {
  name                       = "${var.project_name}-ordenes"
  visibility_timeout_seconds = 360
  message_retention_seconds  = 345600
  sqs_managed_sse_enabled    = true

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.orders_dlq.arn
    maxReceiveCount     = 3
  })

  tags = {
    Name = "${var.project_name}-ordenes"
  }
}