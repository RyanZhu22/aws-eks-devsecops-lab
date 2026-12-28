variable "project_name" {
  description = "Project prefix for EKS and IAM naming"
  type        = string
}

variable "environment" {
  description = "Environment name (e.g. dev, prod)"
  type        = string
  default     = "dev"
}

variable "cluster_name" {
  description = "Amazon EKS cluster name"
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes control plane version"
  type        = string
  default     = "1.32"
}

variable "private_subnet_ids" {
  description = "Private subnet IDs for EKS control plane ENIs and worker nodes"
  type        = list(string)
}

variable "enable_public_endpoint" {
  description = "Expose EKS API endpoint publicly only to admin_cidr_blocks (set false for private-only bastion/VPN in prod)"
  type        = bool
  default     = true
}

variable "admin_cidr_blocks" {
  description = "Strictly scoped /32 admin CIDRs allowed to reach the EKS public API endpoint (never 0.0.0.0/0)"
  type        = list(string)
  default     = ["127.0.0.1/32"]

  validation {
    condition     = !contains(var.admin_cidr_blocks, "0.0.0.0/0")
    error_message = "admin_cidr_blocks must not contain 0.0.0.0/0; pass your /32 IP instead."
  }
}

variable "capacity_type" {
  description = "Managed node group capacity type (SPOT saves ~70% for ephemeral lab; ON_DEMAND for prod)"
  type        = string
  default     = "SPOT"
}

variable "instance_types" {
  description = "EC2 instance types for EKS managed node group"
  type        = list(string)
  default     = ["t3.medium", "t3a.medium"]
}

variable "desired_size" {
  description = "Desired number of worker nodes"
  type        = number
  default     = 2
}

variable "min_size" {
  description = "Minimum number of worker nodes"
  type        = number
  default     = 1
}

variable "max_size" {
  description = "Maximum number of worker nodes"
  type        = number
  default     = 3
}

variable "ssm_parameter_prefix" {
  description = "SSM Parameter Store prefix granted read-only access to External Secrets Operator via IRSA"
  type        = string
}
