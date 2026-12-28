terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }

  # Ephemeral burst stack state separated from permanent foundation (ECR/OIDC)
  # Destroyed after every 2-hour live verification window to stay under HKD 100 budget
  backend "s3" {
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      Layer       = "cluster"
      ManagedBy   = "Terraform"
      FinOps      = "ephemeral-destroy-after-session"
    }
  }
}
