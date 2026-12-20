# Production Readiness Checklist

> **Type:** Pre-Launch Operational Readiness Verification  
> **Base Contract:** [AGENTS.md](../../AGENTS.md) · [deployment-standards.md](../../.ai/standards/deployment-standards.md) · [production-launch.md](../../checklists/production-launch.md) · [disaster-recovery.md](../../.ai/devops/disaster-recovery.md)  
> **Companions:** [release-gates.md](./release-gates.md) · [security-gates.md](./security-gates.md) · [performance-gates.md](./performance-gates.md) · [observability-otel.md](../../.ai/devops/observability-otel.md) · [slo-alerting.md](../../.ai/devops/slo-alerting.md)

---

## 1. Go / No-Go Scoring Summary

| Readiness Pillar | Blocking Weight | Minimum Pass | Status |
|---|---|---|---|
| Infrastructure, TLS & Availability | Mandatory | 100% `[BLOCKER]` items checked | `☐ PASS  ☐ BLOCK` |
| Security, Privacy & Compliance | Mandatory | 100% `[BLOCKER]` items checked | `☐ PASS  ☐ BLOCK` |
| Database, Backups & DR | Mandatory | Restore drill verified within 90 days | `☐ PASS  ☐ BLOCK` |
| Observability, SLOs & Incident Response | Mandatory | Dashboards, alerts & on-call active | `☐ PASS  ☐ BLOCK` |
| Scalability, Caching & Performance | High | Load test & Core Web Vitals pass | `☐ PASS  ☐ COND  ☐ BLOCK` |
| Domain & Operational Readiness | High | Legal, billing, SEO/support verified | `☐ PASS  ☐ COND  ☐ BLOCK` |

---

## 2. Infrastructure, Network & Deployment `[BLOCKER]`

- [ ] Production environment isolated from staging/development (separate accounts/projects, DBs, buckets, queues, and secrets).
- [ ] DNS TTL lowered prior to cutover; HTTPS enforced end-to-end with HSTS and automated TLS renewal.
- [ ] Zero default/dev credentials, debug endpoints, source maps exposed publicly, or open admin ports (`SSH`, `DB`, `Redis` restricted to private network/VPN).
- [ ] Containers run non-root with minimal read-only base image per [security-hardening.md](../../docker/security-hardening.md).
- [ ] Health checks (`/health/live`, `/health/ready`) accurately probe critical dependencies without causing cascading restarts.
- [ ] Graceful shutdown handles `SIGTERM`, drains in-flight requests and queue workers within timeout.
- [ ] Horizontal autoscaling limits, CPU/memory requests & limits, and pod disruption budgets configured.
- [ ] Rate limiting, WAF rules, and DDoS/bot protection active at edge/ingress.
- [ ] Previous production artifact digest pinned and `< 5 min` rollback verified.

## 3. Database, Persistence & Disaster Recovery `[BLOCKER]`

- [ ] Automated daily backups + point-in-time recovery (PITR) enabled and encrypted at rest.
- [ ] Backup restore drill executed and verified via [restore-db.ps1](../../automation/scripts/restore-db.ps1) / [backup-verify.yml](../../automation/github/workflows/backup-verify.yml).
- [ ] Documented RPO and RTO targets signed off against business impact per [disaster-recovery.md](../../checklists/disaster-recovery.md).
- [ ] Connection pooling configured (PgBouncer / ORM pool bounds) sized below DB max connections across peak pod count.
- [ ] Primary DB credentials follow least privilege (no superuser, no `BYPASSRLS` for app role).
- [ ] Migrations follow expand/contract discipline per [database-migration.md](../../checklists/database-migration.md).
- [ ] Data retention, GDPR deletion, and audit-log immutability policies configured per [data-retention-gdpr.md](../../.ai/database/data-retention-gdpr.md).
- [ ] Object storage buckets private by default with signed URL access and lifecycle policies.

## 4. Security & Domain Compliance `[BLOCKER]`

- [ ] [security-gates.md](./security-gates.md) carries `PASS` disposition with zero unresolved Critical/High findings.
- [ ] Production secrets stored exclusively in managed secret store / vault; rotation schedule defined.
- [ ] Multi-tenant isolation verified across DB RLS, cache keys, storage prefixes, and background jobs.
- [ ] Billing/tax/PCI compliance verified where applicable per [billing-pci-tax.md](../../checklists/billing-pci-tax.md).
- [ ] CRM/ERP compliance and immutable audit trail verified where applicable per [crm-erp-compliance.md](../../checklists/crm-erp-compliance.md).
- [ ] CORS allowlist restricted to exact production origins (no wildcard with credentials).
- [ ] Security headers validated against live production URL per [headers.md](../../.ai/security/headers.md).

## 5. Observability, Alerting & On-Call `[BLOCKER]`

- [ ] Structured JSON logging enabled with request/correlation IDs and automated PII/secret redaction per [logging-standards.md](../../.ai/standards/logging-standards.md).
- [ ] Distributed tracing and RED/USE metrics flowing to telemetry backend per [observability-otel.md](../../.ai/devops/observability-otel.md).
- [ ] SLOs defined for availability, latency, and critical business journeys with multi-window burn-rate alerts per [slo-alerting.md](../../.ai/devops/slo-alerting.md).
- [ ] Dead-letter queue (DLQ), backup failure, certificate expiry, disk/pool exhaustion, and elevated 5xx alerts tested end-to-end.
- [ ] Synthetic uptime probes active from external regions covering login/health/core read.
- [ ] On-call rotation, escalation matrix, and incident command roles staffed per [incident-response.md](../../.ai/devops/incident-response.md).
- [ ] Runbooks linked directly inside every paging alert payload.

## 6. Performance, Reliability & Edge Cases `[HIGH]`

- [ ] [performance-gates.md](./performance-gates.md) and [accessibility-gates.md](./accessibility-gates.md) carry `PASS` disposition.
- [ ] Timeouts, exponential backoff with jitter, and circuit breakers configured on every outbound integration.
- [ ] External email, SMS, webhook, and payment gateways switched from sandbox to live keys and verified with smoke test.
- [ ] Idempotency keys enforced on mutating payment, invoice, and webhook endpoints.
- [ ] CDN caching rules bypass authenticated/tenant-private payloads cleanly.
- [ ] Queue worker concurrency, retry ceilings, and poison-message quarantine verified.

## 7. Public Launch, Legal & Support `[STANDARD]`

- [ ] Public marketing/landing SEO verified per [seo-landing-page.md](../../checklists/seo-landing-page.md) (`robots.txt`, sitemap, canonical, OG tags, analytics).
- [ ] Terms of service, privacy policy, cookie consent, and status page published.
- [ ] Customer support escalation channel, known-issues FAQ, and release notes distributed.
- [ ] Cost budgets, cloud billing anomaly alerts, and third-party API quota alerts enabled.
- [ ] Post-launch hypercare window (`48–72h`) scheduled with daily check-in owner.

---

## 8. Pass / Conditional / Block Disposition

| Disposition | Criteria |
|---|---|
| **GO (PASS)** | 100% of Sections 2–5 `[BLOCKER]` items checked; verified restore drill; active on-call & alerting; zero Sev-1/Sev-2 defects |
| **CONDITIONAL GO** | Minor `[STANDARD]` items deferred with owner, workaround, and completion deadline `<= 7 days` post-launch |
| **NO-GO (BLOCK)** | Any unchecked `[BLOCKER]` item, untested backup/restore, missing secret redaction/alerting, active High/Critical vulnerability, or unverified rollback |

## 9. Launch Sign-Off Table

| Role | Name | Date (UTC) | Decision | Notes / Ticket |
|---|---|---|---|---|
| Engineering Lead | — | — | `☐ GO ☐ NO-GO` | — |
| Security Lead | — | — | `☐ GO ☐ NO-GO` | — |
| SRE / DevOps Lead | — | — | `☐ GO ☐ NO-GO` | — |
| Product / Delivery Owner | — | — | `☐ GO ☐ NO-GO` | — |
