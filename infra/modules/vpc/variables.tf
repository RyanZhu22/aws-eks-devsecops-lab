variable "project_name" {
  description = "Project prefix for resource naming"
  type        = string
}

variable "cluster_name" {
  description = "EKS cluster name used for Kubernetes ELB subnet discovery tags"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.20.0.0/16"
}

variable "single_nat_gateway" {
  description = "Use a single NAT Gateway for FinOps cost control (set false for multi-AZ HA in production)"
  type        = bool
  default     = true
}

variable "enable_flow_logs" {
  description = "Enable VPC Flow Logs to CloudWatch Logs"
  type        = bool
  default     = true
}

variable "availability_zones" {
  description = "Explicit pinned Availability Zones (defaults to <region>a and <region>b so AWS AZ expansion never triggers subnet recreation)"
  type        = list(string)
  default     = []
}
