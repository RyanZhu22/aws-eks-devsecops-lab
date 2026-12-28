variable "aws_region" {
  description = "AWS region for permanent foundation resources (ap-east-1 = Hong Kong, ap-southeast-1 = Singapore)"
  type        = string
  default     = "ap-southeast-1"
}

variable "project_name" {
  description = "Project prefix for resource naming and tags"
  type        = string
  default     = "aws-eks-devsecops-lab"
}

variable "github_org" {
  description = "GitHub username or organization name"
  type        = string
  default     = "RyanZhu22"
}

variable "github_repo" {
  description = "GitHub repository name"
  type        = string
  default     = "aws-eks-devsecops-lab"
}

variable "github_owner_id" {
  description = "Permanent numeric GitHub owner ID for immutable OIDC subject claims"
  type        = string
  default     = "109271338"
}

variable "github_repo_id" {
  description = "Permanent numeric GitHub repository ID for immutable OIDC subject claims"
  type        = string
  default     = "1512626701"
}

variable "ecr_repository_name" {
  description = "Private Amazon ECR repository name"
  type        = string
  default     = "lab-service"
}

variable "create_oidc_provider" {
  description = "Set false if your AWS account already has the GitHub Actions OIDC provider"
  type        = bool
  default     = true
}

variable "tf_state_bucket_name" {
  description = "Name of the S3 remote state bucket created by infra/bootstrap"
  type        = string
}
