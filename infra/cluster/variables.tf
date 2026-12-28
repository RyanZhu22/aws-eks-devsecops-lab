variable "aws_region" {
  description = "AWS region for the ephemeral cluster stack (ap-east-1 or ap-southeast-1)"
  type        = string
  default     = "ap-southeast-1"
}

variable "project_name" {
  description = "Project prefix for resource naming"
  type        = string
  default     = "aws-eks-devsecops-lab"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
}

variable "vpc_cidr" {
  description = "VPC CIDR block"
  type        = string
  default     = "10.20.0.0/16"
}

variable "single_nat_gateway" {
  description = "Single NAT Gateway for HKD 100 lab FinOps (set false for multi-AZ HA in prod)"
  type        = bool
  default     = true
}

variable "admin_cidr_blocks" {
  description = "Your public IP in /32 CIDR notation allowed to access the EKS API endpoint (never 0.0.0.0/0)"
  type        = list(string)
  default     = ["127.0.0.1/32"]
}

variable "kubernetes_version" {
  description = "Amazon EKS Kubernetes version"
  type        = string
  default     = "1.32"
}
