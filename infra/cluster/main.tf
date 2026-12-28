locals {
  cluster_name = "${var.project_name}-${var.environment}"
  ssm_prefix   = "/${var.project_name}/${var.environment}/db"
}

module "vpc" {
  source = "../modules/vpc"

  project_name       = var.project_name
  cluster_name       = local.cluster_name
  vpc_cidr           = var.vpc_cidr
  single_nat_gateway = var.single_nat_gateway
  enable_flow_logs   = true
}

module "eks" {
  source = "../modules/eks"

  project_name         = var.project_name
  environment          = var.environment
  cluster_name         = local.cluster_name
  kubernetes_version   = var.kubernetes_version
  private_subnet_ids   = module.vpc.private_subnet_ids
  admin_cidr_blocks    = var.admin_cidr_blocks
  capacity_type        = "SPOT"
  instance_types       = ["t3.medium", "t3a.medium"]
  desired_size         = 2
  min_size             = 1
  max_size             = 3
  ssm_parameter_prefix = local.ssm_prefix
}

module "rds" {
  source = "../modules/rds"

  project_name               = var.project_name
  environment                = var.environment
  vpc_id                     = module.vpc.vpc_id
  isolated_subnet_ids        = module.vpc.isolated_subnet_ids
  allowed_security_group_ids = [module.eks.cluster_primary_security_group_id]
  instance_class             = "db.t4g.micro"
  multi_az                   = false
  deletion_protection        = false
}
