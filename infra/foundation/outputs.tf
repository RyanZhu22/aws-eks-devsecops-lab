output "aws_region" {
  description = "AWS region for GitHub Actions variable AWS_REGION"
  value       = var.aws_region
}

output "ecr_repository_name" {
  description = "ECR repository name for GitHub Actions variable ECR_REPOSITORY"
  value       = module.ecr.repository_name
}

output "ecr_repository_url" {
  description = "Private Amazon ECR repository URI"
  value       = module.ecr.repository_url
}

output "aws_ecr_role_arn" {
  description = "GitHub OIDC IAM Role ARN for GitHub Actions variable AWS_ECR_ROLE_ARN"
  value       = module.github_oidc.ecr_push_role_arn
}

output "aws_tf_plan_role_arn" {
  description = "GitHub OIDC read-only IAM Role ARN for GitHub Actions variable AWS_TF_PLAN_ROLE_ARN"
  value       = module.github_oidc.terraform_plan_role_arn
}
