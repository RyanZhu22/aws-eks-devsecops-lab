terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Configured dynamically via `terraform init -backend-config=backend.hcl`
  # Uses Terraform >= 1.10 native S3 lockfile (USD 0 DynamoDB cost)
  backend "s3" {
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = var.project_name
      Layer     = "foundation"
      ManagedBy = "Terraform"
      FinOps    = "permanent-near-zero-cost"
    }
  }
}
