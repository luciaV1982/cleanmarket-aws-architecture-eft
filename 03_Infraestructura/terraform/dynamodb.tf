# =========================================================
# CLEANMARKET EFT - DYNAMODB
# Carrito y estado de ordenes
# =========================================================

resource "aws_dynamodb_table" "cart" {
  name         = "${var.project_name}-carrito"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "userId"
  range_key    = "productId"

  attribute {
    name = "userId"
    type = "S"
  }

  attribute {
    name = "productId"
    type = "S"
  }

  ttl {
    attribute_name = "expiresAt"
    enabled        = true
  }

  tags = {
    Name = "${var.project_name}-carrito"
  }
}