variable "region" {
  description = "Region AWS para CleanMarket EFT"
  type        = string
  default     = "us-east-1"
}

variable "aws_account_id" {
  description = "Cuenta AWS autorizada para el EFT"
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.aws_account_id))
    error_message = "La cuenta AWS debe contener 12 digitos."
  }
}

variable "project_name" {
  description = "Nombre del proyecto CleanMarket"
  type        = string
  default     = "cleanmarket"
}

variable "vpc_cidr" {
  description = "CIDR principal de la VPC"
  type        = string
  default     = "10.36.0.0/22"
}

variable "availability_zones" {
  description = "Zonas de disponibilidad"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]
}

variable "eks_version" {
  description = "Version de Kubernetes"
  type        = string
  default     = "1.35"
}

variable "db_password" {
  description = "Password de RDS MySQL"
  type        = string
  sensitive   = true
}