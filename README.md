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
├── .github/workflows/   # CI, DevSecOps security gates, and Terraform PR plan workflows
├── app/                 # Containerized backend microservice (non-root multi-stage Dockerfile)
├── infra/               # Modular Terraform code for AWS (VPC, ECR, RDS, EKS, IAM)
├── k8s-gitops/          # Helm charts / Kustomize manifests, Kyverno policies, ArgoCD apps
└── docs/
    ├── postmortems/     # SRE failure drill incident reports (Post-mortems)
    └── learning-notes.md
```

## Progress Tracker
- [x] Week 0: Local WSL2 toolchain, AWS IAM/MFA & budget guardrails, repo bootstrap
- [ ] Weeks 1–4: Containerization, GitHub Actions CI, DevSecOps gates, OIDC → AWS ECR
- [ ] Weeks 5–8: Terraform multi-AZ VPC, AWS EKS/RDS, ArgoCD GitOps, Checkov IaC CI
- [ ] Weeks 9–12: K8s hardening (Kyverno/ESO/NetworkPolicy), Observability, 4 SRE failure drills
