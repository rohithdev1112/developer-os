# DevOps, SRE & Production Operations (`.ai/devops/`)

> **Authority:** Canonical CI/CD, deployment, observability, hardening, scaling, and disaster-recovery specification for Developer OS repositories.
> **Precedence:** Follows `AGENTS.md` and `.ai/security/`. Security and data integrity supersede deployment speed or convenience.

---

## 1. Navigation Map

| File | Scope | Load When |
|---|---|---|
| [cicd-pipelines.md](./cicd-pipelines.md) | Pipeline stages, SHA-pinned Actions, OIDC auth, container scanning/signing, immutable promotion | Authoring or auditing CI/CD workflows |
| [environments-config.md](./environments-config.md) | Environment taxonomy, config validation, secrets lifecycle/rotation, feature flags, leak response | Managing env vars, secrets, or Vault/KMS |
| [zero-downtime-deploy.md](./zero-downtime-deploy.md) | Rolling/Blue-Green/Canary, expand-contract DB migrations, `SIGTERM` draining, K8s probes | Shipping schema changes or deploy pipelines |
| [rollback-strategy.md](./rollback-strategy.md) | Rollback vs roll-forward matrix, artifact/K8s/symlink/CDN rollback runbooks, skew invariants | Planning high-risk releases or recovering bad deploys |
| [observability-otel.md](./observability-otel.md) | OpenTelemetry traces, structured JSON logs, PII redaction, Prometheus metrics & cardinality | Adding telemetry, dashboards, or log pipelines |
| [slo-alerting.md](./slo-alerting.md) | SLI/SLO definitions, error budgets, multi-window burn-rate alerts, on-call hygiene | Defining alert rules or reliability targets |
| [incident-response.md](./incident-response.md) | SEV1–SEV4 matrix, ICS roles, comms templates, containment, security escalation, postmortems | Handling outages or designing runbooks |
| [linux-nginx-hardening.md](./linux-nginx-hardening.md) | CIS Linux baseline, SSH, `nftables`/UFW, `sysctl`, TLS 1.3 Nginx headers & rate limits | Provisioning or auditing servers/reverse proxies |
| [scaling-caching.md](./scaling-caching.md) | Stateless scaling, LB health checks, multi-tier caching, stampede safety, rate limits, DB scaling | Planning capacity or fixing saturation |
| [disaster-recovery.md](./disaster-recovery.md) | RPO/RTO tiers, 3-2-1-1-0 immutable backups, PITR, restore drills, multi-region failover | Configuring backups, DR plans, or game days |

---

## 2. Non-Negotiable Production Gates

1. **Build once, promote everywhere:** Deploy the exact immutable, signed artifact (digest/tarball) verified in staging—never rebuild per environment.
2. **Zero long-lived static cloud credentials in CI:** Use OIDC workload identity federation with short-lived scoped tokens.
3. **Zero committed secrets:** Secrets live in a secret manager/vault, never in Git, container layers, CI logs, or tickets. Pre-commit + CI secret scanning enabled.
4. **Reversible, expand-contract database changes:** Never combine destructive schema drops/renames with code that still depends on old columns in a single deploy.
5. **Instant rollback path verified before deploy:** Artifact rollback completes in `< 2 minutes` without running destructive `down()` migrations.
6. **Observability before launch:** Every production service emits structured JSON logs (redacted), W3C Trace Context spans, and RED/Golden Signal metrics wired to burn-rate alerts with linked runbooks.
7. **Least-privilege infrastructure:** Non-root containers/services, default-deny firewall ingress, private subnets for databases/caches, TLS 1.2+/1.3 everywhere in transit.
8. **Tested backups, not assumed backups:** Automated backups are encrypted, immutable (object-lock/air-gapped), and verified via scheduled restore drills measuring real RTO/RPO.
9. **Blameless learning loop:** Every SEV1/SEV2 incident produces a tracked postmortem with SMART remediation actions and owner/due dates.

---

## 3. Cross-Domain References

- Universal contract: `AGENTS.md`
- Security standards: `.ai/security/owasp-top10.md`, `.ai/security/owasp-api-top10.md`
- Database engines & pooling: `.ai/database/postgresql.md`, `.ai/database/mysql.md`, `.ai/database/mongodb.md`
- PHP runtime & FPM deployment: `.ai/php/deployment-fpm-nginx.md`, `.ai/php/queues-cron.md`
- Existing Docker & workflow stubs: `docker/README.md`, `.github/workflows/README.md`

---

## 4. AI Agent Rules for Infrastructure & CI/CD Changes

- **Never** execute destructive production commands (schema drops, volume deletes, force-pushes, secret rotation without coordinated cutover, firewall flushes) without explicit human approval.
- Treat CI workflow files (`.github/workflows/*`, `.gitlab-ci.yml`), Dockerfiles, Terraform/IaC, and Nginx configs as **security-critical production code**.
- Validate syntax/policies locally where tools exist (`actionlint`, `nginx -t`, `terraform validate`, `hadolint`, `docker compose config`) before reporting completion.
- Pin external action SHAs, container image digests, and tool versions explicitly—avoid floating `:latest` tags.
