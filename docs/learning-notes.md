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
