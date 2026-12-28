output "state_bucket_name" {
  description = "S3 bucket name for Terraform remote state and native S3 lockfiles"
  value       = aws_s3_bucket.tfstate.id
}

output "state_bucket_arn" {
  description = "ARN of the Terraform remote state S3 bucket"
  value       = aws_s3_bucket.tfstate.arn
}

output "aws_region" {
  description = "Region where the Terraform remote state bucket was provisioned"
  value       = var.aws_region
}

output "foundation_backend_hcl" {
  description = "Copy into infra/foundation/backend.hcl (gitignored) to initialize remote state"
  value       = <<-EOT
    bucket       = "${aws_s3_bucket.tfstate.id}"
    key          = "foundation/terraform.tfstate"
    region       = "${var.aws_region}"
    encrypt      = true
    use_lockfile = true
  EOT
}

output "cluster_backend_hcl" {
  description = "Copy into infra/cluster/backend.hcl (gitignored) to initialize ephemeral cluster state"
  value       = <<-EOT
    bucket       = "${aws_s3_bucket.tfstate.id}"
    key          = "cluster/terraform.tfstate"
    region       = "${var.aws_region}"
    encrypt      = true
    use_lockfile = true
  EOT
}
