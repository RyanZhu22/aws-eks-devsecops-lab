SHELL := /usr/bin/env bash
AWS_REGION ?= ap-east-1
REPO ?= RyanZhu22/aws-eks-devsecops-lab

.PHONY: help aws-check app-test app-scan tf-fmt tf-validate tf-scan bootstrap-up foundation-init foundation-plan foundation-up gh-set-vars

help: ## Show available DevSecOps & FinOps automation targets
	@grep -E '^[a-zA-Z0-9_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-18s\033[0m %s\n", $$1, $$2}'

aws-check: ## Verify AWS CLI credentials and target region before running Terraform
	@aws sts get-caller-identity --region "$(AWS_REGION)" >/dev/null || { \
		echo "ERROR: AWS credentials not configured or region '$(AWS_REGION)' not enabled."; \
		echo "Run 'aws configure' first (or pass AWS_REGION=ap-southeast-1 if ap-east-1 is not opted in)."; \
		exit 1; \
	}

app-test: ## Run Maven Checkstyle and unit tests locally
	cd app && mvn -B checkstyle:check test

app-scan: ## Run local Gitleaks + Trivy SCA/Dockerfile security gates
	gitleaks detect --source . --verbose --redact
	trivy fs --scanners vuln,misconfig --severity HIGH,CRITICAL --exit-code 1 app

tf-fmt: ## Format all Terraform files recursively
	terraform fmt -recursive infra

tf-validate: ## Validate all Terraform root stacks offline (no AWS creds needed)
	@for stack in infra/bootstrap infra/foundation; do \
		echo "=== Validating $$stack ==="; \
		terraform -chdir="$$stack" init -backend=false -input=false >/dev/null && \
		terraform -chdir="$$stack" validate; \
	done

tf-scan: ## Run local Trivy IaC misconfiguration scan on infra/
	trivy config --severity HIGH,CRITICAL --exit-code 1 infra

bootstrap-up: aws-check ## One-time: create S3 remote state bucket (~HKD 0/month)
	@set -euo pipefail; \
	terraform -chdir=infra/bootstrap init; \
	terraform -chdir=infra/bootstrap apply -var="aws_region=$(AWS_REGION)"; \
	terraform -chdir=infra/bootstrap output -raw foundation_backend_hcl > infra/foundation/backend.hcl; \
	echo "Wrote infra/foundation/backend.hcl"

foundation-init: aws-check ## Initialize foundation stack against S3 remote state
	terraform -chdir=infra/foundation init -backend-config=backend.hcl

foundation-plan: aws-check ## Plan permanent near-zero-cost foundation (ECR + GitHub OIDC)
	@set -euo pipefail; \
	BUCKET=$$(terraform -chdir=infra/bootstrap output -raw state_bucket_name); \
	test -n "$$BUCKET"; \
	terraform -chdir=infra/foundation plan \
		-var="aws_region=$(AWS_REGION)" \
		-var="tf_state_bucket_name=$$BUCKET"

foundation-up: aws-check ## Apply permanent near-zero-cost foundation (ECR + GitHub OIDC)
	@set -euo pipefail; \
	if [ ! -s infra/foundation/backend.hcl ]; then \
		terraform -chdir=infra/bootstrap output -raw foundation_backend_hcl > infra/foundation/backend.hcl; \
	fi; \
	terraform -chdir=infra/foundation init -backend-config=backend.hcl; \
	BUCKET=$$(terraform -chdir=infra/bootstrap output -raw state_bucket_name); \
	test -n "$$BUCKET"; \
	terraform -chdir=infra/foundation apply \
		-var="aws_region=$(AWS_REGION)" \
		-var="tf_state_bucket_name=$$BUCKET"

gh-set-vars: ## Sync Terraform foundation outputs to GitHub Actions repo variables (zero static secrets)
	@set -euo pipefail; \
	REGION=$$(terraform -chdir=infra/foundation output -raw aws_region); \
	ECR_ROLE=$$(terraform -chdir=infra/foundation output -raw aws_ecr_role_arn); \
	TF_ROLE=$$(terraform -chdir=infra/foundation output -raw aws_tf_plan_role_arn); \
	ECR_REPO=$$(terraform -chdir=infra/foundation output -raw ecr_repository_name); \
	BUCKET=$$(terraform -chdir=infra/bootstrap output -raw state_bucket_name); \
	for v in "$$REGION" "$$ECR_ROLE" "$$TF_ROLE" "$$ECR_REPO" "$$BUCKET"; do \
		if [ -z "$$v" ]; then echo "ERROR: Missing Terraform output. Run 'make bootstrap-up' and 'make foundation-up' first."; exit 1; fi; \
	done; \
	gh variable set AWS_REGION --repo "$(REPO)" --body "$$REGION"; \
	gh variable set AWS_ECR_ROLE_ARN --repo "$(REPO)" --body "$$ECR_ROLE"; \
	gh variable set AWS_TF_PLAN_ROLE_ARN --repo "$(REPO)" --body "$$TF_ROLE"; \
	gh variable set ECR_REPOSITORY --repo "$(REPO)" --body "$$ECR_REPO"; \
	gh variable set TF_STATE_BUCKET --repo "$(REPO)" --body "$$BUCKET"; \
	echo "GitHub Actions variables configured for OIDC push & PR plan."
