SHELL := /usr/bin/env bash
AWS_REGION ?= ap-southeast-1
REPO ?= RyanZhu22/aws-eks-devsecops-lab

.PHONY: help aws-check app-test app-scan tf-fmt tf-validate tf-scan k8s-validate k8s-scan bootstrap-up foundation-init foundation-plan foundation-up gh-set-vars cluster-plan cluster-up cluster-down cluster-kubeconfig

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
	@for stack in infra/bootstrap infra/foundation infra/cluster; do \
		echo "=== Validating $$stack ==="; \
		terraform -chdir="$$stack" init -backend=false -input=false >/dev/null && \
		terraform -chdir="$$stack" validate; \
	done

tf-scan: ## Run local Trivy IaC misconfiguration scan on infra/
	trivy config --severity HIGH,CRITICAL --exit-code 1 infra

k8s-validate: ## Render Kustomize overlays (kind, eks & observability) and validate Grafana JSON
	@for overlay in overlays/kind overlays/eks observability; do \
		echo "=== Rendering k8s-gitops/$$overlay ==="; \
		kubectl kustomize "k8s-gitops/$$overlay" >/dev/null && echo "OK: $$overlay"; \
	done
	@ruby -ryaml -rjson -e 'd = YAML.load_file("k8s-gitops/observability/grafana-dashboard-configmap.yaml"); j = JSON.parse(d["data"]["lab-service-sre-overview.json"]); puts "OK: Grafana dashboard (\"#{j["title"]}\", #{j["panels"].size} panels)"'

k8s-scan: ## Render Kustomize overlays and run Trivy K8s misconfiguration scan
	@set -euo pipefail; \
	TMP_DIR=$$(mktemp -d); \
	trap 'rm -rf "$$TMP_DIR"' EXIT; \
	for overlay in kind eks; do \
		kubectl kustomize "k8s-gitops/overlays/$$overlay" > "$$TMP_DIR/$$overlay.yaml"; \
	done; \
	kubectl kustomize "k8s-gitops/observability" > "$$TMP_DIR/observability.yaml"; \
	trivy config --severity HIGH,CRITICAL --exit-code 1 "$$TMP_DIR"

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

cluster-plan: aws-check ## Plan ephemeral VPC + EKS + RDS stack with your /32 public IP
	@set -euo pipefail; \
	MY_IP="$$(curl -fsS https://checkip.amazonaws.com | tr -d '[:space:]')/32"; \
	echo "Restricting EKS API public access strictly to $$MY_IP"; \
	if [ ! -s infra/cluster/backend.hcl ]; then \
		terraform -chdir=infra/bootstrap output -raw cluster_backend_hcl > infra/cluster/backend.hcl; \
	fi; \
	terraform -chdir=infra/cluster init -backend-config=backend.hcl; \
	terraform -chdir=infra/cluster plan \
		-var="aws_region=$(AWS_REGION)" \
		-var="admin_cidr_blocks=[\"$$MY_IP\"]"

cluster-up: aws-check ## Spin up ephemeral VPC + EKS + RDS (~HKD 1.65/hr — ALWAYS run 'make cluster-down' after session!)
	@set -euo pipefail; \
	MY_IP="$$(curl -fsS https://checkip.amazonaws.com | tr -d '[:space:]')/32"; \
	echo "=== FinOps Reminder: EKS+NAT+RDS costs ~HKD 1.65/hr. Set a 2-hour timer and run 'make cluster-down' when done! ==="; \
	echo "Restricting EKS API public access strictly to $$MY_IP"; \
	if [ ! -s infra/cluster/backend.hcl ]; then \
		terraform -chdir=infra/bootstrap output -raw cluster_backend_hcl > infra/cluster/backend.hcl; \
	fi; \
	terraform -chdir=infra/cluster init -backend-config=backend.hcl; \
	terraform -chdir=infra/cluster apply \
		-var="aws_region=$(AWS_REGION)" \
		-var="admin_cidr_blocks=[\"$$MY_IP\"]"

cluster-kubeconfig: aws-check ## Configure local kubectl to talk to the live EKS cluster
	@set -euo pipefail; \
	CLUSTER=$$(terraform -chdir=infra/cluster output -raw cluster_name); \
	aws eks update-kubeconfig --region "$(AWS_REGION)" --name "$$CLUSTER"

cluster-down: aws-check ## Destroy ephemeral VPC + EKS + RDS stack immediately (preserves permanent ECR + OIDC)
	@set -euo pipefail; \
	MY_IP="$$(curl -fsS https://checkip.amazonaws.com | tr -d '[:space:]')/32"; \
	terraform -chdir=infra/cluster init -backend-config=backend.hcl; \
	terraform -chdir=infra/cluster destroy \
		-var="aws_region=$(AWS_REGION)" \
		-var="admin_cidr_blocks=[\"$$MY_IP\"]"
