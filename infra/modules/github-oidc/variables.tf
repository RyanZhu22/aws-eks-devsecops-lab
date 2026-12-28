variable "project_name" {
  description = "Project prefix for IAM role and policy naming"
  type        = string
}

variable "github_org" {
  description = "GitHub username or organization owning the repository"
  type        = string
}

variable "github_repo" {
  description = "GitHub repository name allowed to assume OIDC roles"
  type        = string
}

variable "github_owner_id" {
  description = "Permanent numeric GitHub owner ID for immutable OIDC subject pinning (prevents repo-rename hijacking)"
  type        = string
  default     = ""
}

variable "github_repo_id" {
  description = "Permanent numeric GitHub repository ID for immutable OIDC subject pinning"
  type        = string
  default     = ""
}

variable "deploy_branch" {
  description = "Branch allowed to push immutable container images to ECR"
  type        = string
  default     = "main"
}

variable "create_oidc_provider" {
  description = "Set to false if token.actions.githubusercontent.com OIDC provider already exists in this AWS account"
  type        = bool
  default     = true
}

variable "ecr_repository_arn" {
  description = "Exact ARN of the ECR repository that CI is allowed to push into"
  type        = string
}

variable "tf_state_bucket_arn" {
  description = "ARN of the Terraform remote state S3 bucket for read-only PR planning"
  type        = string
}
