# Learning Notes & Troubleshooting Log

Record every real error you hit and how you fixed it — these become your strongest interview stories.

## Week 0
- Configured WSL2 Ubuntu 26.04 + Docker Engine integration + AWS CLI v2 / Terraform / kubectl / Helm / Trivy / Checkov.
- Secured AWS root with MFA, created AWS Budgets (`monthly-lab-budget` + zero-spend guardrail), and configured dedicated IAM user `ryan-admin` with MFA for local CLI.

## Week 1
- Built Java 21 + Spring Boot microservice with PostgreSQL CRUD, Actuator `/liveness` & `/readiness` (DB-backed), and `/actuator/prometheus` metrics.
- Resolved Java 21 + Alpine container Mockito dynamic agent restriction by configuring explicit `-javaagent` for `byte-buddy-agent` in `maven-surefire-plugin`.
- Verified hardened multi-stage `Dockerfile` (`eclipse-temurin:21-jre-alpine`, `138MB` content size, `uid=10001` non-root, `read_only: true` root filesystem).
- Initial `trivy image` scan confirmed `0` Alpine OS CVEs (thanks to `apk upgrade --no-cache`) while uncovering transitive JAR CVEs (Tomcat/Jackson/Spring) queued for Week 3 DevSecOps gate remediation.

## Day 1 Sprint (DevSecOps CVE Remediation & Shift-Left CI)
- Audited `app/pom.xml` with `trivy fs` and uncovered **20 HIGH/CRITICAL transitive CVEs** (11 CRITICAL, 9 HIGH) across Spring Boot `3.5.16` (reached OSS EOL on 2026-06-30), Spring Framework `6.2.19`, Tomcat `10.1.55`, Jackson `2.21.4`, and PostgreSQL driver `42.7.11`.
- Fixed the root cause instead of adding `.trivyignore` waivers: upgraded `spring-boot-starter-parent` from EOL `3.5.16` to actively supported `4.2.1`, migrated to modular Spring Boot 4 starters (`spring-boot-starter-webmvc`, `spring-boot-starter-webmvc-test`, `spring-boot-micrometer-metrics-test`), and replaced removed `@AutoConfigureObservability` with `@AutoConfigureMetrics`.
- Verified `mvn -B clean checkstyle:check test package` passes (`3/3` tests green) and `trivy fs` dropped from **20 HIGH/CRITICAL → 0 vulnerabilities across all severities**.
- Implemented `.github/workflows/ci.yml` with least-privilege permissions, SHA256-verified Gitleaks secret scanning (`--redact`), Semgrep SAST (Java + Dockerfile + secrets), Maven Checkstyle/tests, Trivy FS/misconfig + container image `HIGH/CRITICAL` blocking gates, non-root `10001:10001` runtime assertion, SARIF upload, CycloneDX SBOM artifact, and GitHub OIDC → Amazon ECR immutable-tag push (zero static AWS keys).

## Day 2 Sprint (Lifecycle-Separated Terraform Foundation, OIDC & IaC DevSecOps)
- Designed `infra/` with strict **blast-radius & FinOps lifecycle separation**:
  - `infra/bootstrap`: S3 remote state bucket (versioned, TLS-only bucket policy, all public access blocked, lifecycle expiry for old state versions, Terraform `>= 1.10` native S3 `use_lockfile = true` with USD 0 DynamoDB cost).
  - `infra/foundation`: Permanent near-zero-cost layer (`modules/ecr` immutable tag + scan-on-push + 5-image retention cap; `modules/github-oidc` with 2 separated roles — `ecr-push` locked strictly to `main` branch + exact ECR repo ARN, and `terraform-plan` read-only PR role limited to `*.tfstate` read and `*.tflock` write only).
  - Documented FinOps security tradeoffs explicitly via justified Checkov inline annotations (SSE-S3 AES256 vs USD 1/mo KMS CMK to stay strictly under HKD 100 lab budget).
- Added `.github/workflows/terraform-pr.yml` (`terraform fmt -check`, `terraform validate`, Trivy IaC `HIGH/CRITICAL` gate, Checkov compliance gate, and read-only OIDC PR Plan comments) plus root `Makefile` with one-command `make gh-set-vars`.

## Day 3 Sprint (Ephemeral VPC + Private RDS + EKS + IRSA Cluster Stack)
- Built `infra/cluster/` as an ephemeral blast-radius-isolated stack (`make cluster-up` / `make cluster-down` ~HKD 1.65/hr) separated from permanent `infra/foundation/` so tearing down EKS/NAT/RDS after every 2-hour live session never touches Amazon ECR or GitHub OIDC.
- `modules/vpc`: 3-tier 2-AZ network (Public ALB/NAT, Private App/EKS, Isolated Data/RDS with zero internet route), locked default security group, VPC Flow Logs, toggleable `single_nat_gateway` FinOps switch, and free S3 Gateway VPC Endpoint to keep ECR image layer pulls off NAT Gateway data billing.
- `modules/rds`: Isolated PostgreSQL 16 (`db.t4g.micro`), TLS enforced (`rds.force_ssl=1`), SG ingress restricted strictly to EKS primary SG port 5432, `random_password` stored in free KMS-encrypted AWS SSM Parameter Store (`SecureString`, USD 0/mo) for External Secrets Operator.
- `modules/eks`: EKS 1.32 with `API_AND_CONFIG_MAP` Access Entries, `/32` admin CIDR validation (blocks `0.0.0.0/0`), full control-plane audit logs, Spot Managed Node Group (`t3.medium`/`t3a.medium`) with Launch Template enforcing IMDSv2 (`http_put_response_hop_limit = 1` to block Pod node-role theft) + encrypted gp3 EBS, plus OIDC/IRSA roles for ESO and `lab-service`.

## Live AWS OIDC Activation (ap-southeast-1)
- Discovered `ap-east-1` (Hong Kong) was not opted in on the AWS account (`InvalidClientTokenId`); aligned `Makefile`, CI workflows, and Terraform defaults to `ap-southeast-1` (Singapore).
- Provisioned near-zero-cost permanent foundation in AWS account `616532056168`: S3 remote state bucket with native S3 `.tflock` locking, private immutable ECR (`lab-service`), and GitHub OIDC IAM roles.
- **Real-world 2026 OIDC pitfall caught live**: First PR #4 `Terraform Plan (Read-Only OIDC)` failed with `Not authorized to perform sts:AssumeRoleWithWebIdentity`. Querying `gh api repos/RyanZhu22/aws-eks-devsecops-lab/actions/oidc/customization/sub` revealed GitHub enforces **Immutable Subject Claims** (`use_immutable_subject: true`), emitting `repo:RyanZhu22@109271338/aws-eks-devsecops-lab@1512626701:...` to defend against repo-rename/resurrection hijacking. Fixed root cause by pinning exact numeric `github_owner_id` & `github_repo_id` with `StringEquals` (no wildcards!).
- Also fixed `.github/workflows/ci.yml` to support `workflow_dispatch` on `main` and check `aws ecr describe-images` before push so immutable-tag CI reruns stay idempotent.

## Day 4 Sprint (Kubernetes GitOps, Policy-as-Code & CI-to-CD Promotion)
- Completed `k8s-gitops/` using modern Kustomize v5 (`labels:` with `includeSelectors: false` so `managed-by` labels never mutate `NetworkPolicy`/`Service` selectors):
  - `base/`: `restricted` Pod Security Standard namespace, `automountServiceAccountToken: false`, non-root `uid=10001`, `readOnlyRootFilesystem: true`, `capabilities.drop: [ALL]`, `RuntimeDefault` seccomp, `startup`/`readiness`/`liveness` probes, `preStop: sleep 10` + `terminationGracePeriodSeconds: 35` for zero-downtime rolling updates (`maxUnavailable: 0`), `HPA`, `PDB`, and `default-deny-all` `NetworkPolicy` (explicitly allowing CoreDNS 53 & Prometheus scrape 8080).
  - `overlays/kind/`: Free local dev overlay (no committed passwords — expects imperative secret) for HKD 0 SRE drills.
  - `overlays/eks/`: AWS EKS overlay pinned to live ECR immutable tag `sha-e620b3d`, IRSA ServiceAccount annotation, External Secrets Operator syncing free KMS-encrypted SSM Parameter Store (`SecureString`), AWS ALB Ingress, and CIDR-scoped ALB/RDS `NetworkPolicy`.
  - `policies/kyverno/`: Admission guardrails blocking `:latest`/untagged images and enforcing non-root + read-only root filesystem.
  - `argocd/application-eks.yaml`: Pull-based GitOps Application with `automated.prune` & `selfHeal`.
- Connected full **CI → GitOps CD** loop via `promote-gitops` job in `.github/workflows/ci.yml` (bumps `newTag` to `sha-<short>` with `[skip ci]`). Note for banking production: switch direct `main` push to opening an automated promotion PR protected by branch approval rules.
- Added `.github/workflows/k8s-pr.yml` (SHA256-verified `kubeconform` schema validation + Trivy K8s + Checkov K8s compliance gates on rendered manifests).

## Observability Stack (Prometheus + Grafana + Alertmanager)
- Added declarative **`kube-prometheus-stack` (`96.11.1`)** monitoring stack under `k8s-gitops/observability/` managed via multi-source ArgoCD `Application` (`k8s-gitops/argocd/application-monitoring.yaml`):
  - `ServiceMonitor` scraping Spring Boot `/actuator/prometheus` every `15s`.
  - `PrometheusRule` with 6 real SRE alerts: 5xx error ratio SLO burn (`> 5%`), P99 latency (`> 300ms`), container memory saturation (`> 80%` limit — early warning before `OOMKilled` Exit Code 137), JVM GC pause (`> 500ms`), CrashLoop restarts, and unavailable replicas.
  - Auto-provisioned Grafana dashboard (`grafana_dashboard: "1"` sidecar ConfigMap) with 10 panels covering **RED Golden Signals + Container Cgroup Memory vs Limit + JVM Heap + GC Pause + CPU + Replicas**.
  - FinOps sizing: `retention: 2d`, compact CPU/memory limits, ClusterIP + `kubectl port-forward` (avoids paying for a second public ALB).
