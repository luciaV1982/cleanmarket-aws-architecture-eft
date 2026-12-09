resource "aws_ecr_repository" "get_products" {
  name         = "${var.project_name}-get-products"
  force_delete = true
}

resource "aws_ecr_repository" "create_product" {
  name         = "${var.project_name}-create-product"
  force_delete = true
}

resource "aws_ecr_repository" "update_product" {
  name         = "${var.project_name}-update-product"
  force_delete = true
}

resource "aws_ecr_repository" "delete_product" {
  name         = "${var.project_name}-delete-product"
  force_delete = true
}
