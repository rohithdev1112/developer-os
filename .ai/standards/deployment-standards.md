# Deployment Standards

> **Base Contract:** [base-contract.md](./base-contract.md).  
> **Scope:** Staging and production deployments across Node.js, Next.js, PHP-FPM/Nginx, containers, and databases.

---

## 1. Environment & Promotion Parity

- **`[DEP-1]`** Environments (`local -> ci -> staging -> production`) `MUST` share identical container/runtime versions, strict TLS/security headers, and non-root execution posture.
- **`[DEP-2]`** Production credentials, databases, buckets, queues, and signing keys `MUST` be strictly isolated from non-production environments.
- **`[DEP-3]`** Config/secrets inject at runtime from Vault/Cloud Secrets/OIDC — never baked into Docker images or committed files. Fail fast on missing/invalid boot env schema.

---

## 2. Zero-Downtime Runtime Rules

- **`[DEP-4]` Separate Health Probes:** Expose `/healthz` (process liveness only — no DB ping) and `/readyz` (critical dependencies ready for traffic).
- **`[DEP-5]` Graceful Shutdown:** Handle `SIGTERM`: stop accepting new requests, finish in-flight requests within drain window, close DB/Redis/queue handles cleanly, exit `0`.
- **`[DEP-6]` Migration Sequencing:** Execute backward-compatible **expand** migrations before traffic shifts; execute destructive **contract** drops only in a later release after old code is retired.
- **`[DEP-7]` Skew Safety:** Serve immutable hashed frontend assets alongside previous release chunks during rollout; keep queue job envelopes backward-compatible across adjacent versions.

---

## 3. Post-Deploy Verification & Abort Triggers

Monitor for the agreed observation window (minimum 15 minutes for standard, 30–60 minutes for high-risk billing/auth releases):
- 5xx error rate & auth-failure spikes
- p95/p99 latency vs baseline
- DB lock waits, replication lag, and connection pool saturation
- Queue depth, retry rates, and DLQ additions

**Immediate Rollback Trigger:** Any SLO burn-rate breach, sustained 5xx spike, failed synthetic checkout/login canary, or data-integrity alert.

---

## 4. Verification Gate
- **Operational Specs:** [../../docs/deployment-standards.md](../../docs/deployment-standards.md), [../devops/zero-downtime-deploy.md](../devops/zero-downtime-deploy.md), [../devops/rollback-strategy.md](../devops/rollback-strategy.md).
- **Checklists:** [../../checklists/production-launch.md](../../checklists/production-launch.md) and [../../checklists/database-migration.md](../../checklists/database-migration.md).

## Cross-References
- [./release-standards.md](./release-standards.md) · [./docker-standards.md](./docker-standards.md) · [./cicd-standards.md](./cicd-standards.md) · [../devops/observability-otel.md](../devops/observability-otel.md)
