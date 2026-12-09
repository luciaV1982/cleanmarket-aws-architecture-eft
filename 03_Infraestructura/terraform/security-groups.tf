# =========================================================
# CLEANMARKET EFT - SECURITY GROUPS
# =========================================================

# Security Group Lambda Process-Order

resource "aws_security_group" "lambda" {
  name        = "${var.project_name}-sg-lambda"
  description = "Security Group Lambda Process Order"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-sg-lambda"
  }
}

# Security Group RDS MySQL

resource "aws_security_group" "rds" {
  name        = "${var.project_name}-sg-rds"
  description = "Security Group RDS MySQL privado"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-sg-rds"
  }
}

# =========================================================
# LAMBDA -> RDS MYSQL
# =========================================================

resource "aws_vpc_security_group_egress_rule" "lambda_to_rds" {
  security_group_id            = aws_security_group.lambda.id
  referenced_security_group_id = aws_security_group.rds.id

  description = "Lambda hacia MySQL"
  ip_protocol = "tcp"
  from_port   = 3306
  to_port     = 3306
}

resource "aws_vpc_security_group_ingress_rule" "rds_from_lambda" {
  security_group_id            = aws_security_group.rds.id
  referenced_security_group_id = aws_security_group.lambda.id

  description = "MySQL desde Lambda Process Order"
  ip_protocol = "tcp"
  from_port   = 3306
  to_port     = 3306
}

# =========================================================
# LAMBDA -> DYNAMODB MEDIANTE VPC ENDPOINT
# =========================================================

resource "aws_vpc_security_group_egress_rule" "lambda_to_dynamodb" {
  security_group_id = aws_security_group.lambda.id
  prefix_list_id    = aws_vpc_endpoint.dynamodb.prefix_list_id

  description = "HTTPS hacia DynamoDB"
  ip_protocol = "tcp"
  from_port   = 443
  to_port     = 443
}
resource "aws_vpc_security_group_ingress_rule" "rds_from_eks" {
  security_group_id            = aws_security_group.rds.id
  referenced_security_group_id = aws_eks_cluster.main.vpc_config[0].cluster_security_group_id
  description                  = "MySQL desde EKS"
  ip_protocol                  = "tcp"
  from_port                    = 3306
  to_port                      = 3306
}
