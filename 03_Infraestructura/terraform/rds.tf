resource "aws_db_subnet_group" "rds" {
  name       = "${var.project_name}-db-subnet-group"
  subnet_ids = [aws_subnet.data_1a.id, aws_subnet.data_1b.id]
}
resource "aws_db_instance" "mysql" {
  identifier               = "${var.project_name}-db"
  engine                   = "mysql"
  instance_class           = "db.t3.micro"
  allocated_storage        = 20
  storage_type             = "gp2"
  storage_encrypted        = true
  db_name                  = "cleanmarket"
  username                 = "alumno"
  password                 = var.db_password
  port                     = 3306
  multi_az                 = true
  db_subnet_group_name     = aws_db_subnet_group.rds.name
  vpc_security_group_ids   = [aws_security_group.rds.id]
  publicly_accessible      = false
  backup_retention_period  = 1
  skip_final_snapshot      = true
  deletion_protection      = false
  delete_automated_backups = true
}
