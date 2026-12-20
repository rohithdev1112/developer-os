# Docker & Container Standards

> **Base Contract:** [base-contract.md](./base-contract.md).  
> **Scope:** All `Dockerfile*`, `docker-compose*.yml`, `.dockerignore`, and container runtime manifests.

---

## 1. Image Build Rules

1. **`[DCK-1]` Multi-Stage Builds:** Production images `MUST` separate build/dev dependencies from minimal runtime stages (no compilers, test runners, or package caches in runtime layers).
2. **`[DCK-2]` Pinned Bases:** Base images `MUST` pin explicit minor versions (and digest `@sha256:...` for production builds). Never use `:latest` in production Dockerfiles.
3. **`[DCK-3]` Layer & Context Hygiene:** Every image directory `MUST` provide `.dockerignore` excluding `.git`, `node_modules`, `vendor`, `.env*`, keys, logs, and build artifacts. Copy lockfiles before source for deterministic cache hits.
4. **`[DCK-4]` Zero Secrets in Layers:** `MUST NOT` pass secrets via `ENV`, `ARG`, or `COPY .env`. Use BuildKit `--mount=type=secret` for build-time auth and runtime secret injection only.
5. **`[DCK-5]` PID 1 Signal Handling:** Node/app containers `MUST` use an init reaper (`tini` / `dumb-init` / `--init`) or handle `SIGTERM` directly so graceful shutdown works.

---

## 2. Runtime Hardening Rules

1. **`[DCK-6]` Non-Root Execution:** Runtime stages `MUST` execute as a dedicated non-root UID/GID (`USER node` / UID >= 1000).
2. **`[DCK-7]` Least Privilege:** Set `security_opt: ["no-new-privileges:true"]`, `cap_drop: ["ALL"]` (adding back only minimal required caps for DB entrypoints), and `read_only: true` with bounded `noexec,nosuid,nodev` `tmpfs` mounts where supported.
3. **`[DCK-8]` Network Isolation:** Bind local DB/Redis ports to `127.0.0.1` only; keep internal data-plane services on `internal: true` networks.
4. **`[DCK-9]` Healthchecks & Limits:** Define explicit `healthcheck` probes, `depends_on: { condition: service_healthy }`, and CPU/memory resource limits in Compose/orchestrators.

---

## 3. Verification Gate
- **Automated:** `hadolint` on Dockerfiles, `docker compose config --quiet`, Trivy container CVE scan (blocking Critical/High unmitigated), SBOM generation (`.github/workflows/docker-build.yml`).
- **Deep Hardening Guide:** [../../docker/security-hardening.md](../../docker/security-hardening.md).

## Cross-References
- [../../docker/README.md](../../docker/README.md) · [./deployment-standards.md](./deployment-standards.md) · [./cicd-standards.md](./cicd-standards.md) · [../security/supply-chain.md](../security/supply-chain.md)
