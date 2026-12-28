output "repository_arn" {
  description = "ARN of the Amazon ECR repository"
  value       = aws_ecr_repository.this.arn
}

output "repository_name" {
  description = "Name of the Amazon ECR repository"
  value       = aws_ecr_repository.this.name
}

output "repository_url" {
  description = "Full registry URI for pushing and pulling container images"
  value       = aws_ecr_repository.this.repository_url
}
