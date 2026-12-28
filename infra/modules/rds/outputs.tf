output "db_endpoint" {
  description = "PostgreSQL RDS endpoint (host:port)"
  value       = aws_db_instance.this.endpoint
}

output "db_address" {
  description = "PostgreSQL RDS hostname"
  value       = aws_db_instance.this.address
}

output "rds_security_group_id" {
  description = "Security group ID attached to RDS"
  value       = aws_security_group.rds.id
}

output "ssm_parameter_prefix" {
  description = "SSM Parameter Store prefix for External Secrets Operator"
  value       = local.ssm_prefix
}

output "ssm_parameter_arns" {
  description = "Exact ARNs of the encrypted SSM parameters for least-privilege IRSA"
  value = [
    aws_ssm_parameter.db_url.arn,
    aws_ssm_parameter.db_username.arn,
    aws_ssm_parameter.db_password.arn,
  ]
}
