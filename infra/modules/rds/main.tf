resource "random_password" "db" {
  length           = 24
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
}

resource "aws_db_subnet_group" "this" {
  name        = "${var.project_name}-${var.environment}-db-subnets"
  description = "Isolated subnets for PostgreSQL RDS (zero internet route)"
  subnet_ids  = var.isolated_subnet_ids
}

resource "aws_security_group" "rds" {
  name        = "${var.project_name}-${var.environment}-rds-sg"
  description = "Allow PostgreSQL 5432 ingress solely from approved EKS security groups"
  vpc_id      = var.vpc_id

  tags = {
    Name = "${var.project_name}-${var.environment}-rds-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "postgres_from_eks" {
  count = length(var.allowed_security_group_ids)

  security_group_id            = aws_security_group.rds.id
  description                  = "Allow PostgreSQL TCP 5432 from EKS workloads"
  referenced_security_group_id = var.allowed_security_group_ids[count.index]
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
}

resource "aws_db_parameter_group" "postgres16" {
  name   = "${var.project_name}-${var.environment}-pg16"
  family = "postgres16"

  # Enforce TLS in transit for all PostgreSQL connections
  parameter {
    name  = "rds.force_ssl"
    value = "1"
  }
}

#trivy:ignore:AVD-AWS-0080 AWS-managed RDS encryption key used instead of KMS CMK (USD 1/mo) for lab FinOps; use KMS CMK in prod.
#trivy:ignore:AVD-AWS-0133 Performance Insights disabled on db.t4g.micro lab instance; enable with KMS in production.
#trivy:ignore:AVD-AWS-0077 Backup retention set to 1 day for ephemeral 2-hour burst lab; set >= 7 days in production.
resource "aws_db_instance" "this" {
  #checkov:skip=CKV_AWS_157:Single-AZ used for ephemeral 2-hour burst lab (HKD 100 budget); set multi_az=true in production.
  #checkov:skip=CKV_AWS_293:Deletion protection toggled via var.deletion_protection so ephemeral lab tears down cleanly; true in prod.
  #checkov:skip=CKV_AWS_353:Performance Insights unsupported/unneeded on ephemeral db.t4g.micro lab; enable in production.
  #checkov:skip=CKV_AWS_354:Performance Insights disabled for ephemeral lab FinOps; enable with KMS CMK in production.
  #checkov:skip=CKV_AWS_118:Enhanced Monitoring disabled for ephemeral lab cost control; enable in production.
  #checkov:skip=CKV2_AWS_30:Query logging omitted on lab instance to minimize CloudWatch log volume; enable pgaudit in prod.
  #checkov:skip=CKV2_AWS_60:IAM auth enabled alongside SSM SecureString credentials; enforce IAM-only auth in prod if desired.
  identifier     = "${var.project_name}-${var.environment}-pg"
  engine         = "postgres"
  engine_version = "16.8"
  instance_class = var.instance_class

  allocated_storage     = 20
  max_allocated_storage = 30
  storage_type          = "gp3"
  storage_encrypted     = true

  db_name  = var.db_name
  username = var.db_username
  password = random_password.db.result
  port     = 5432

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.rds.id]
  parameter_group_name   = aws_db_parameter_group.postgres16.name
  publicly_accessible    = false
  multi_az               = var.multi_az

  iam_database_authentication_enabled = true
  auto_minor_version_upgrade          = true
  copy_tags_to_snapshot               = true
  backup_retention_period             = 1
  skip_final_snapshot                 = true
  deletion_protection                 = var.deletion_protection
  ca_cert_identifier                  = "rds-ca-rsa2048-g1"
  enabled_cloudwatch_logs_exports     = ["postgresql", "upgrade"]
}

# ------------------------------------------------------------------------------
# Zero-Cost Encrypted Runtime Secrets via AWS SSM Parameter Store (Standard)
# External Secrets Operator syncs these into Kubernetes via IRSA (USD 0/month)
# ------------------------------------------------------------------------------
locals {
  ssm_prefix = "/${var.project_name}/${var.environment}/db"
  jdbc_url   = "jdbc:postgresql://${aws_db_instance.this.address}:${aws_db_instance.this.port}/${var.db_name}?sslmode=require"
}

#trivy:ignore:AVD-AWS-0095 Uses AWS-managed alias/aws/ssm KMS key (USD 0/mo) instead of CMK (USD 1/mo) for lab FinOps.
resource "aws_ssm_parameter" "db_url" {
  #checkov:skip=CKV_AWS_337:Uses AWS-managed alias/aws/ssm KMS key (USD 0/mo) for HKD 100 lab budget; use KMS CMK in prod.
  name        = "${local.ssm_prefix}/url"
  description = "TLS-enforced PostgreSQL JDBC connection URL for lab-service"
  type        = "SecureString"
  value       = local.jdbc_url
}

#trivy:ignore:AVD-AWS-0095 Uses AWS-managed alias/aws/ssm KMS key (USD 0/mo) instead of CMK (USD 1/mo) for lab FinOps.
resource "aws_ssm_parameter" "db_username" {
  #checkov:skip=CKV_AWS_337:Uses AWS-managed alias/aws/ssm KMS key (USD 0/mo) for HKD 100 lab budget; use KMS CMK in prod.
  name        = "${local.ssm_prefix}/username"
  description = "PostgreSQL username for lab-service"
  type        = "SecureString"
  value       = var.db_username
}

#trivy:ignore:AVD-AWS-0095 Uses AWS-managed alias/aws/ssm KMS key (USD 0/mo) instead of CMK (USD 1/mo) for lab FinOps.
resource "aws_ssm_parameter" "db_password" {
  #checkov:skip=CKV_AWS_337:Uses AWS-managed alias/aws/ssm KMS key (USD 0/mo) for HKD 100 lab budget; use KMS CMK in prod.
  name        = "${local.ssm_prefix}/password"
  description = "Generated PostgreSQL password for lab-service"
  type        = "SecureString"
  value       = random_password.db.result
}
