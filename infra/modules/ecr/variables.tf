variable "repository_name" {
  description = "Name of the private Amazon ECR repository"
  type        = string
}

variable "max_image_count" {
  description = "Maximum number of sha-tagged immutable images to retain (FinOps storage cap)"
  type        = number
  default     = 5
}

variable "force_delete" {
  description = "Allow deleting repository even when images exist (false by default for safety)"
  type        = bool
  default     = false
}
