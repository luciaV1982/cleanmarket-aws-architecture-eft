# =========================================================
# CLEANMARKET EFT - RED VPC MULTI-AZ
# =========================================================

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

# =========================================================
# SUBREDES PUBLICAS - ALB Y NAT
# =========================================================

resource "aws_subnet" "public_1a" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 3, 0)
  availability_zone = var.availability_zones[0]

  map_public_ip_on_launch = false

  tags = {
    Name                     = "${var.project_name}-public-1a"
    "kubernetes.io/role/elb" = "1"
  }
}

resource "aws_subnet" "public_1b" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 3, 1)
  availability_zone = var.availability_zones[1]

  map_public_ip_on_launch = false

  tags = {
    Name                     = "${var.project_name}-public-1b"
    "kubernetes.io/role/elb" = "1"
  }
}

# =========================================================
# SUBREDES PRIVADAS APP - EKS Y LAMBDA
# =========================================================

resource "aws_subnet" "app_1a" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 3, 2)
  availability_zone = var.availability_zones[0]

  tags = {
    Name                              = "${var.project_name}-app-1a"
    "kubernetes.io/role/internal-elb" = "1"
  }
}

resource "aws_subnet" "app_1b" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 3, 3)
  availability_zone = var.availability_zones[1]

  tags = {
    Name                              = "${var.project_name}-app-1b"
    "kubernetes.io/role/internal-elb" = "1"
  }
}

# =========================================================
# SUBREDES PRIVADAS DATA - RDS
# =========================================================

resource "aws_subnet" "data_1a" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 3, 4)
  availability_zone = var.availability_zones[0]

  tags = {
    Name = "${var.project_name}-data-1a"
  }
}

resource "aws_subnet" "data_1b" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 3, 5)
  availability_zone = var.availability_zones[1]

  tags = {
    Name = "${var.project_name}-data-1b"
  }
}

# =========================================================
# INTERNET GATEWAY
# =========================================================

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-igw"
  }
}

# =========================================================
# ELASTIC IP Y NAT GATEWAY
# Un NAT para optimizar costos del laboratorio
# =========================================================

resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name = "${var.project_name}-nat-eip"
  }
}

resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public_1a.id

  depends_on = [aws_internet_gateway.igw, aws_route_table_association.public_1a]

  tags = {
    Name = "${var.project_name}-nat"
  }
}

# =========================================================
# ROUTE TABLE PUBLICA
# =========================================================

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name = "${var.project_name}-rt-public"
  }
}

resource "aws_route_table_association" "public_1a" {
  subnet_id      = aws_subnet.public_1a.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "public_1b" {
  subnet_id      = aws_subnet.public_1b.id
  route_table_id = aws_route_table.public.id
}

# =========================================================
# ROUTE TABLE PRIVADA APP
# =========================================================

resource "aws_route_table" "app" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }

  tags = {
    Name = "${var.project_name}-rt-app"
  }
}

resource "aws_route_table_association" "app_1a" {
  subnet_id      = aws_subnet.app_1a.id
  route_table_id = aws_route_table.app.id
}

resource "aws_route_table_association" "app_1b" {
  subnet_id      = aws_subnet.app_1b.id
  route_table_id = aws_route_table.app.id
}

# =========================================================
# ROUTE TABLE PRIVADA DATA
# Sin ruta de salida a Internet
# =========================================================

resource "aws_route_table" "data" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-rt-data"
  }
}

resource "aws_route_table_association" "data_1a" {
  subnet_id      = aws_subnet.data_1a.id
  route_table_id = aws_route_table.data.id
}

resource "aws_route_table_association" "data_1b" {
  subnet_id      = aws_subnet.data_1b.id
  route_table_id = aws_route_table.data.id
}