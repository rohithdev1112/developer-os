# Developer Automation & DevOps Foundation — Module 6 Index

> **Base Contract:** Inherits [../AGENTS.md](../AGENTS.md), [../.ai/standards/base-contract.md](../.ai/standards/base-contract.md), [../.ai/standards/docker-standards.md](../.ai/standards/docker-standards.md), and [../.ai/standards/cicd-standards.md](../.ai/standards/cicd-standards.md).  
> **Non-Duplication Rule:** Existing baseline files in `.github/`, `docker/`, `.devcontainer/`, `Makefile`, `renovate.json`, and `scripts/` remain untouched from Modules 1–5. This module adds complementary enterprise templates, cross-platform orchestrators, and release/version/commit automation.

---

## Existing Baseline Cross-References (Modules 1–5)
- **Root Runners & Policies:** [../Makefile](../Makefile) · [../Taskfile.yml](../Taskfile.yml) · [../renovate.json](../renovate.json) · [../commitlint.config.js](../commitlint.config.js) · [../lefthook.yml](../lefthook.yml)
- **GitHub Baseline:** [../.github/workflows/README.md](../.github/workflows/README.md) · [../.github/CODEOWNERS](../.github/CODEOWNERS) · [../.github/dependabot.yml](../.github/dependabot.yml) · [../.github/PULL_REQUEST_TEMPLATE.md](../.github/PULL_REQUEST_TEMPLATE.md)
- **Container Baseline:** [../docker/README.md](../docker/README.md) · [../docker/security-hardening.md](../docker/security-hardening.md) · [../.devcontainer/README.md](../.devcontainer/README.md)
- **Core Scripts:** [../scripts/README.md](../scripts/README.md) (`bootstrap-dev`, `new-project`, `sync-ai-config`, `generate-adr`, `check-secrets`, `cut-release`, `validate-repo`)

---

## Module 6 Structure

| Area | Contents |
|---|---|
| `./github/` | Labels config (`labels.json`, `labels.yml`), `release-template.md`, `release-drafter.yml`, enterprise `CODEOWNERS` & `dependabot` templates, `renovate-presets.json`, specialized PR/Issue templates, 6 extra reusable GitHub Actions workflows |
| `./devcontainer/` | Fullstack DB & PHP Dev Container presets + sidecar Compose override + hardening guide |
| `./docker/` | CI/tools RN Dockerfile, local observability Compose (`OTel + Prometheus + Grafana`), full enterprise local infra Compose (`PostgreSQL + Redis + Mailpit + MinIO`) |
| `./scripts/` | Cross-platform PowerShell (5.1/7+), Bash (`set -euo pipefail`), and zero-dep Node `.mjs` automation: update, DB backup/restore, env validation, security scan, dep audit, format, lint, test, build, SemVer bump, changelog generator, commit check |
| `./configs/` | Machine-readable `changelog.config.json`, `versioning.config.json`, `commitlint.enterprise.json` |
