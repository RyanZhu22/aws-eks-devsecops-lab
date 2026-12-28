output "oidc_provider_arn" {
  description = "ARN of the GitHub Actions OIDC identity provider"
  value       = local.oidc_provider_arn
}

output "ecr_push_role_arn" {
  description = "IAM Role ARN assumed by GitHub Actions main branch to push images to ECR"
  value       = aws_iam_role.ecr_push.arn
}

output "terraform_plan_role_arn" {
  description = "IAM Role ARN assumed by GitHub Actions PR workflows for read-only terraform plan"
  value       = aws_iam_role.terraform_plan.arn
}
