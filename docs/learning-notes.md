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
