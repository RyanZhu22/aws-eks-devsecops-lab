variable "project_name" {
  description = "Project prefix for RDS and SSM resource naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment (e.g. dev, prod)"
  type        = string
  default     = "dev"
}

variable "vpc_id" {
  description = "VPC ID where RDS is deployed"
  type        = string
}

variable "isolated_subnet_ids" {
  description = "Isolated subnet IDs for the DB subnet group (no internet route)"
  type        = list(string)
}

variable "allowed_security_group_ids" {
  description = "Security Group IDs allowed to reach PostgreSQL port 5432 (e.g. EKS cluster SG)"
  type        = list(string)
}

variable "db_name" {
  description = "Initial PostgreSQL database name"
  type        = string
  default     = "labdb"
}

variable "db_username" {
  description = "Master database username"
  type        = string
  default     = "labuser"
}

variable "instance_class" {
  description = "RDS instance class (db.t4g.micro minimizes lab cost)"
  type        = string
  default     = "db.t4g.micro"
}

variable "multi_az" {
  description = "Enable Multi-AZ standby (false for ephemeral lab FinOps; true in production)"
  type        = bool
  default     = false
}

variable "deletion_protection" {
  description = "Enable deletion protection (false for ephemeral burst lab so make cluster-down succeeds; true in production)"
  type        = bool
  default     = false
}
