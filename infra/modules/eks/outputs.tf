output "cluster_name" {
  description = "Amazon EKS cluster name"
  value       = aws_eks_cluster.this.name
}

output "cluster_endpoint" {
  description = "Amazon EKS Kubernetes API server endpoint"
  value       = aws_eks_cluster.this.endpoint
}

output "cluster_primary_security_group_id" {
  description = "Primary EKS cluster security group ID attached to control plane and managed nodes"
  value       = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
}

output "oidc_provider_arn" {
  description = "EKS OIDC provider ARN for IRSA"
  value       = aws_iam_openid_connect_provider.eks.arn
}

output "eso_role_arn" {
  description = "IRSA IAM Role ARN for External Secrets Operator"
  value       = aws_iam_role.eso.arn
}

output "app_role_arn" {
  description = "IRSA IAM Role ARN for lab-service Pods"
  value       = aws_iam_role.app.arn
}
