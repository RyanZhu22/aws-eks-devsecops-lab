data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# ------------------------------------------------------------------------------
# EKS Control Plane IAM Role & Audit Log Group
# ------------------------------------------------------------------------------
data "aws_iam_policy_document" "eks_cluster_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["eks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "eks_cluster" {
  name               = "${var.cluster_name}-cluster-role"
  assume_role_policy = data.aws_iam_policy_document.eks_cluster_trust.json
}

resource "aws_iam_role_policy_attachment" "eks_cluster_policy" {
  role       = aws_iam_role.eks_cluster.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
}

#trivy:ignore:AVD-AWS-0017 AWS-managed CloudWatch encryption used instead of KMS CMK (USD 1/mo) for lab FinOps; use KMS CMK in prod.
resource "aws_cloudwatch_log_group" "eks" {
  #checkov:skip=CKV_AWS_158:AWS-managed CloudWatch encryption used instead of KMS CMK (USD 1/mo) for HKD 100 lab budget; use KMS in prod.
  #checkov:skip=CKV_AWS_338:7-day log retention for ephemeral burst lab; set >= 365 days in HKMA-regulated production.
  name              = "/aws/eks/${var.cluster_name}/cluster"
  retention_in_days = 7
}

#trivy:ignore:AVD-AWS-0039 KMS CMK envelope encryption (USD 1/mo) omitted in HKD 100 lab; secrets are synced dynamically via ESO from encrypted SSM Parameter Store.
#trivy:ignore:AVD-AWS-0040 Public endpoint restricted strictly to /32 admin_cidr_blocks (0.0.0.0/0 blocked by variable validation); disable public endpoint with VPN/bastion in prod.
resource "aws_eks_cluster" "this" {
  #checkov:skip=CKV_AWS_58:KMS CMK (USD 1/mo) omitted for HKD 100 lab budget; enable envelope encryption in production.
  #checkov:skip=CKV_AWS_39:Public API access is restricted to /32 admin_cidr_blocks (never 0.0.0.0/0) so local kubectl works without a paid bastion/VPN.
  name     = var.cluster_name
  version  = var.kubernetes_version
  role_arn = aws_iam_role.eks_cluster.arn

  access_config {
    authentication_mode                         = "API_AND_CONFIG_MAP"
    bootstrap_cluster_creator_admin_permissions = true
  }

  vpc_config {
    subnet_ids              = var.private_subnet_ids
    endpoint_private_access = true
    endpoint_public_access  = var.enable_public_endpoint
    public_access_cidrs     = var.admin_cidr_blocks
  }

  enabled_cluster_log_types = [
    "api",
    "audit",
    "authenticator",
    "controllerManager",
    "scheduler",
  ]

  depends_on = [
    aws_cloudwatch_log_group.eks,
    aws_iam_role_policy_attachment.eks_cluster_policy,
  ]
}

# ------------------------------------------------------------------------------
# Worker Nodes (IMDSv2 hop_limit=1 blocks Pods from stealing node EC2 IAM role!)
# ------------------------------------------------------------------------------
data "aws_iam_policy_document" "eks_nodes_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "eks_nodes" {
  name               = "${var.cluster_name}-node-role"
  assume_role_policy = data.aws_iam_policy_document.eks_nodes_trust.json
}

resource "aws_iam_role_policy_attachment" "node_worker" {
  role       = aws_iam_role.eks_nodes.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy"
}

resource "aws_iam_role_policy_attachment" "node_cni" {
  role       = aws_iam_role.eks_nodes.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy"
}

resource "aws_iam_role_policy_attachment" "node_ecr_ro" {
  role       = aws_iam_role.eks_nodes.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}

resource "aws_launch_template" "nodes" {
  name_prefix = "${var.cluster_name}-node-"

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_size           = 20
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name = "${var.cluster_name}-worker"
    }
  }
}

resource "aws_eks_node_group" "this" {
  cluster_name    = aws_eks_cluster.this.name
  node_group_name = "${var.cluster_name}-ng"
  node_role_arn   = aws_iam_role.eks_nodes.arn
  subnet_ids      = var.private_subnet_ids
  capacity_type   = var.capacity_type
  instance_types  = var.instance_types

  scaling_config {
    desired_size = var.desired_size
    min_size     = var.min_size
    max_size     = var.max_size
  }

  update_config {
    max_unavailable = 1
  }

  launch_template {
    id      = aws_launch_template.nodes.id
    version = aws_launch_template.nodes.latest_version
  }

  depends_on = [
    aws_iam_role_policy_attachment.node_worker,
    aws_iam_role_policy_attachment.node_cni,
    aws_iam_role_policy_attachment.node_ecr_ro,
  ]
}

# ------------------------------------------------------------------------------
# Managed EKS Add-ons
# ------------------------------------------------------------------------------
resource "aws_eks_addon" "vpc_cni" {
  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = "vpc-cni"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"
}

resource "aws_eks_addon" "kube_proxy" {
  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = "kube-proxy"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"
}

resource "aws_eks_addon" "coredns" {
  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = "coredns"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  depends_on = [aws_eks_node_group.this]
}

# ------------------------------------------------------------------------------
# EKS OIDC Identity Provider for IRSA (Pod-level Least Privilege)
# ------------------------------------------------------------------------------
data "tls_certificate" "eks" {
  url = aws_eks_cluster.this.identity[0].oidc[0].issuer
}

resource "aws_iam_openid_connect_provider" "eks" {
  url             = aws_eks_cluster.this.identity[0].oidc[0].issuer
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = [data.tls_certificate.eks.certificates[0].sha1_fingerprint]
}

locals {
  oidc_issuer_host = replace(aws_eks_cluster.this.identity[0].oidc[0].issuer, "https://", "")
  account_id       = data.aws_caller_identity.current.account_id
  region_name      = data.aws_region.current.region
  ssm_path_clean   = trimprefix(var.ssm_parameter_prefix, "/")
}

# ------------------------------------------------------------------------------
# IRSA Role 1: External Secrets Operator (reads ONLY lab-service SSM params)
# ------------------------------------------------------------------------------
data "aws_iam_policy_document" "eso_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.eks.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.oidc_issuer_host}:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.oidc_issuer_host}:sub"
      values   = ["system:serviceaccount:external-secrets:external-secrets"]
    }
  }
}

resource "aws_iam_role" "eso" {
  name               = "${var.cluster_name}-irsa-eso"
  description        = "IRSA role for External Secrets Operator scoped strictly to lab-service SSM parameters"
  assume_role_policy = data.aws_iam_policy_document.eso_trust.json
}

data "aws_iam_policy_document" "eso_ssm_read" {
  statement {
    sid    = "ReadLabServiceSSMParameters"
    effect = "Allow"
    actions = [
      "ssm:GetParameter",
      "ssm:GetParameters",
      "ssm:GetParametersByPath",
    ]
    resources = [
      "arn:aws:ssm:${local.region_name}:${local.account_id}:parameter/${local.ssm_path_clean}",
      "arn:aws:ssm:${local.region_name}:${local.account_id}:parameter/${local.ssm_path_clean}/*",
    ]
  }
}

resource "aws_iam_policy" "eso_ssm_read" {
  name   = "${var.cluster_name}-irsa-eso-ssm-read"
  policy = data.aws_iam_policy_document.eso_ssm_read.json
}

resource "aws_iam_role_policy_attachment" "eso_ssm_read" {
  role       = aws_iam_role.eso.name
  policy_arn = aws_iam_policy.eso_ssm_read.arn
}

# ------------------------------------------------------------------------------
# IRSA Role 2: lab-service Application Pod (explicit zero-privilege identity)
# ------------------------------------------------------------------------------
data "aws_iam_policy_document" "app_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.eks.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.oidc_issuer_host}:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.oidc_issuer_host}:sub"
      values   = ["system:serviceaccount:lab-app:lab-service"]
    }
  }
}

resource "aws_iam_role" "app" {
  name               = "${var.cluster_name}-irsa-lab-service"
  description        = "Dedicated IRSA identity for lab-service Pods (prevents fallback to node IAM role)"
  assume_role_policy = data.aws_iam_policy_document.app_trust.json
}
