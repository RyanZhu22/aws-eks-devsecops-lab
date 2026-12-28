variable "aws_region" {
  description = "Primary AWS region for remote state storage (ap-east-1 = Hong Kong, ap-southeast-1 = Singapore)"
  type        = string
  default     = "ap-southeast-1"
}

variable "project_name" {
  description = "Project prefix used for resource naming and tagging"
  type        = string
  default     = "aws-eks-devsecops-lab"
}
