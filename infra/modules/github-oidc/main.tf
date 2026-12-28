data "aws_caller_identity" "current" {}

resource "aws_iam_openid_connect_provider" "github" {
  count = var.create_oidc_provider ? 1 : 0

  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
  thumbprint_list = [
    "6938fd4d98bab03faadb97b34396831e3780aea1",
    "1c58a3a8518e8759bf075b76b750d4f2df264fcd",
  ]
}

data "aws_iam_openid_connect_provider" "existing" {
  count = var.create_oidc_provider ? 0 : 1
  url   = "https://token.actions.githubusercontent.com"
}

locals {
  oidc_provider_arn = var.create_oidc_provider ? aws_iam_openid_connect_provider.github[0].arn : data.aws_iam_openid_connect_provider.existing[0].arn
  github_sub_prefix = (
    var.github_owner_id != "" && var.github_repo_id != ""
    ? "repo:${var.github_org}@${var.github_owner_id}/${var.github_repo}@${var.github_repo_id}"
    : "repo:${var.github_org}/${var.github_repo}"
  )
  account_id = data.aws_caller_identity.current.account_id
}

# ------------------------------------------------------------------------------
# Role 1: Least-Privilege ECR Push Role (strictly locked to main branch only)
# ------------------------------------------------------------------------------
data "aws_iam_policy_document" "ecr_push_trust" {
  statement {
    sid     = "GitHubActionsMainBranchOIDC"
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["${local.github_sub_prefix}:ref:refs/heads/${var.deploy_branch}"]
    }
  }
}

resource "aws_iam_role" "ecr_push" {
  name                 = "${var.project_name}-gha-ecr-push"
  description          = "Assumed by GitHub Actions on main branch via OIDC to push scanned immutable images to ECR"
  assume_role_policy   = data.aws_iam_policy_document.ecr_push_trust.json
  max_session_duration = 3600
}

#checkov:skip=CKV_AWS_356:AWS ecr:GetAuthorizationToken API does not support resource-level ARN constraints.
data "aws_iam_policy_document" "ecr_push_permissions" {
  statement {
    sid       = "ECRAuthToken"
    effect    = "Allow"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid    = "ECRRepositoryPushScoped"
    effect = "Allow"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:CompleteLayerUpload",
      "ecr:DescribeImages",
      "ecr:DescribeRepositories",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:UploadLayerPart",
    ]
    resources = [var.ecr_repository_arn]
  }
}

resource "aws_iam_policy" "ecr_push" {
  name        = "${var.project_name}-gha-ecr-push-policy"
  description = "Least-privilege push policy scoped to the lab-service ECR repository"
  policy      = data.aws_iam_policy_document.ecr_push_permissions.json
}

resource "aws_iam_role_policy_attachment" "ecr_push" {
  role       = aws_iam_role.ecr_push.name
  policy_arn = aws_iam_policy.ecr_push.arn
}

# ------------------------------------------------------------------------------
# Role 2: Read-Only Terraform Plan Role for PRs (state read + *.tflock lock only)
# ------------------------------------------------------------------------------
data "aws_iam_policy_document" "terraform_plan_trust" {
  statement {
    sid     = "GitHubActionsPRPlanOIDC"
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "${local.github_sub_prefix}:pull_request",
        "${local.github_sub_prefix}:ref:refs/heads/${var.deploy_branch}",
      ]
    }
  }
}

resource "aws_iam_role" "terraform_plan" {
  name                 = "${var.project_name}-gha-tf-plan"
  description          = "Assumed by GitHub Actions PR workflows via OIDC for read-only terraform plan"
  assume_role_policy   = data.aws_iam_policy_document.terraform_plan_trust.json
  max_session_duration = 3600
}

data "aws_iam_policy_document" "terraform_plan_permissions" {
  statement {
    sid       = "ReadTerraformStateBucket"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [var.tf_state_bucket_arn]
  }

  statement {
    sid       = "ReadTerraformStateObjects"
    effect    = "Allow"
    actions   = ["s3:GetObject"]
    resources = ["${var.tf_state_bucket_arn}/*.tfstate"]
  }

  statement {
    sid    = "ManageNativeS3LockfileOnly"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject",
    ]
    resources = ["${var.tf_state_bucket_arn}/*.tflock"]
  }

  statement {
    sid    = "ReadFoundationECR"
    effect = "Allow"
    actions = [
      "ecr:DescribeRepositories",
      "ecr:GetLifecyclePolicy",
      "ecr:GetRepositoryPolicy",
      "ecr:ListTagsForResource",
    ]
    resources = [var.ecr_repository_arn]
  }

  statement {
    sid    = "ReadFoundationIAM"
    effect = "Allow"
    actions = [
      "iam:GetOpenIDConnectProvider",
      "iam:GetRole",
      "iam:GetRolePolicy",
      "iam:GetPolicy",
      "iam:GetPolicyVersion",
      "iam:ListAttachedRolePolicies",
      "iam:ListRolePolicies",
      "iam:ListPolicyVersions",
      "iam:ListRoleTags",
      "iam:ListPolicyTags",
      "iam:ListOpenIDConnectProviderTags",
    ]
    resources = [
      local.oidc_provider_arn,
      "arn:aws:iam::${local.account_id}:role/${var.project_name}-gha-*",
      "arn:aws:iam::${local.account_id}:policy/${var.project_name}-gha-*",
    ]
  }
}

resource "aws_iam_policy" "terraform_plan" {
  name        = "${var.project_name}-gha-tf-plan-policy"
  description = "Read-only Terraform plan policy with S3 lockfile-only write scope"
  policy      = data.aws_iam_policy_document.terraform_plan_permissions.json
}

resource "aws_iam_role_policy_attachment" "terraform_plan" {
  role       = aws_iam_role.terraform_plan.name
  policy_arn = aws_iam_policy.terraform_plan.arn
}
