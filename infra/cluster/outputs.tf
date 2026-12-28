output "vpc_id" {
  description = "Provisioned VPC ID"
  value       = module.vpc.vpc_id
}

output "cluster_name" {
  description = "Amazon EKS cluster name"
  value       = module.eks.cluster_name
}

output "configure_kubectl" {
  description = "Command to configure local kubectl for this EKS cluster"
  value       = "aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks.cluster_name}"
}

output "rds_endpoint" {
  description = "Private PostgreSQL RDS endpoint"
  value       = module.rds.db_endpoint
}

output "ssm_parameter_prefix" {
  description = "Encrypted SSM Parameter Store prefix for External Secrets Operator"
  value       = module.rds.ssm_parameter_prefix
}

output "eso_role_arn" {
  description = "IRSA Role ARN for External Secrets Operator"
  value       = module.eks.eso_role_arn
}

output "app_role_arn" {
  description = "IRSA Role ARN for lab-service Pods"
  value       = module.eks.app_role_arn
}
