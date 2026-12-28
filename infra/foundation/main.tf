module "ecr" {
  source = "../modules/ecr"

  repository_name = var.ecr_repository_name
  max_image_count = 5
}

module "github_oidc" {
  source = "../modules/github-oidc"

  project_name         = var.project_name
  github_org           = var.github_org
  github_repo          = var.github_repo
  github_owner_id      = var.github_owner_id
  github_repo_id       = var.github_repo_id
  deploy_branch        = "main"
  create_oidc_provider = var.create_oidc_provider
  ecr_repository_arn   = module.ecr.repository_arn
  tf_state_bucket_arn  = "arn:aws:s3:::${var.tf_state_bucket_name}"
}
