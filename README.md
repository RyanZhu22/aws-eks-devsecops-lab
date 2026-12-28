# AWS EKS DevSecOps & SRE Reference Architecture

A production-oriented cloud-native reference lab demonstrating end-to-end **DevSecOps CI/CD**, **Terraform IaC on AWS**, **GitOps (ArgoCD)**, **Kubernetes security hardening**, **observability**, and **SRE incident post-mortems**.

## Architecture Goals
- **Shift-Left Security (DevSecOps)**: Automated linting, unit tests, SAST (Semgrep), secret scanning (Gitleaks), container CVE gating (Trivy), SBOM generation, and IaC compliance checks (Checkov).
- **Zero Long-Lived CI Credentials**: GitHub Actions authenticates to AWS ECR via **GitHub OIDC** and least-privilege IAM Roles.
- **Reproducible Cloud Infrastructure**: Modular Terraform provisioning multi-AZ VPC, private RDS, AWS Secrets Manager, and Amazon EKS (with IRSA).
- **GitOps & Runtime Hardening**: Declarative delivery with ArgoCD, External Secrets Operator, Kyverno policy-as-code, and default-deny `NetworkPolicy`.
- **Operational Resilience (SRE)**: Prometheus/Grafana/Loki observability, SLI/SLO alerts, and documented failure drills.

## Repository Structure
```text
.
├── .github/workflows/   # App DevSecOps CI (OIDC -> ECR) & Terraform IaC security/plan CI
├── app/                 # Hardened Java 21 Spring Boot 4 microservice (non-root multi-stage Dockerfile)
├── infra/               # Lifecycle-separated modular Terraform (bootstrap, foundation, cluster)
│   ├── bootstrap/       # S3 remote state bucket + native S3 lockfile (TLS-only, versioned)
│   ├── foundation/      # Permanent near-zero-cost layer (ECR + GitHub OIDC IAM roles)
│   └── modules/         # Reusable Terraform modules (ecr, github-oidc, vpc, rds, eks)
├── k8s-gitops/          # Helm/Kustomize manifests, Kyverno policies, ESO, ArgoCD apps
├── docs/
│   ├── postmortems/     # Blameless SRE failure drill incident post-mortems
│   └── learning-notes.md
└── Makefile             # Standardized local validation, FinOps up/down, and GitHub var sync
```

## Architecture Milestones
- [x] **Phase 1 — Hardened Microservice & DevSecOps CI**: Java 21 / Spring Boot 4.2.1 (0 HIGH/CRITICAL CVEs), non-root `uid=10001` multi-stage image, Gitleaks, Semgrep SAST, Checkstyle + unit tests, Trivy FS/Image blocking gates, SARIF upload, CycloneDX SBOM.
- [x] **Phase 2 — Terraform Remote State, GitHub OIDC & IaC Security CI**: Lifecycle-separated S3 remote state (`use_lockfile`), immutable Amazon ECR with FinOps retention cap, branch-pinned GitHub OIDC roles (zero static AWS keys), Trivy + Checkov PR gates.
- [x] **Phase 3 — Modular VPC / RDS / EKS & ArgoCD GitOps (Code Complete)**: 2-AZ VPC, private PostgreSQL, Amazon EKS (IRSA), Kustomize `base` + `kind`/`eks` overlays, External Secrets Operator (SSM), Default-Deny `NetworkPolicy`, Kyverno policies, ArgoCD app, CI→GitOps tag promotion, and K8s DevSecOps CI.
- [ ] **Phase 4 — Observability, Live Cluster Verification & SRE Failure Drills**: `kube-prometheus-stack` (Prometheus + Grafana + Alertmanager) manifests & dashboard complete; next up: live `kind`/EKS verification & 3+ blameless post-mortems.
