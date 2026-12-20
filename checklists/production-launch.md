# Production Launch Checklist (Go-Live Readiness)

Run prior to launching a **new service, product, or major multi-tenant module** to production traffic.

---

## Security & Compliance `[BLOCKER]`

- [ ] Completed [Security Audit Checklist](./security-audit.md) and [Security Assessment](../docs/templates/security-assessment.md) signed off.
- [ ] Zero public exposure on databases, Redis, message brokers, internal admin tools, or metrics endpoints.
- [ ] TLS 1.3 (min 1.2), HSTS, strict CSP, `X-Content-Type-Options`, `Referrer-Policy`, and CORS allowlist verified live via curl/scanner.
- [ ] Rate limiting & WAF rules active on auth, signup, password reset, public APIs, and upload endpoints; trusted proxy CIDRs configured explicitly.
- [ ] Multi-tenant RLS `FORCE` verified with automated cross-tenant negative test against production-like DB role (non-superuser, no `BYPASSRLS`).
- [ ] Legal/privacy essentials live (Privacy Policy, Terms, DPA, cookie consent if required, GDPR export/delete workflow verified).
- [ ] Dedicated secrets rotated for production (zero reuse of dev/staging keys or default credentials).

## Reliability, Capacity & DR `[BLOCKER]`

- [ ] Load/stress test executed at `>= 2x` expected peak RPS confirming latency SLO, DB connection pool headroom, and autoscaling triggers.
- [ ] Outbound dependency timeouts, retries (idempotent only), circuit breakers, and graceful degradation verified.
- [ ] Health (`/health/live`) and readiness (`/health/ready`) probes configured with zero external SaaS dependencies inside liveness.
- [ ] Automated encrypted backups + PITR enabled; **restore drill executed and timed** against target RPO/RTO (see [Disaster Recovery Checklist](./disaster-recovery.md)).
- [ ] Multi-AZ redundancy configured for DB and stateless app tier; zero single-node points of failure for Tier 0/1 systems.

## Observability & Incident Readiness `[BLOCKER]`

- [ ] Structured JSON logs flowing with PII/secret redaction verified in real log sink.
- [ ] Dashboards live for RED metrics, DB saturation, cache hit rate, queue depth/age, DLQ, and business KPIs.
- [ ] Alerts routed to real on-call paging (test page acknowledged!) with linked [Runbooks](../docs/templates/runbook.md).
- [ ] Status page configured and incident comms roles assigned.
- [ ] Synthetic uptime probes monitoring critical public + auth + API flows from external regions.

## Domain & UX Verification `[HIGH]`

- [ ] Domain checklists signed off if applicable: [Billing/PCI/Tax](./billing-pci-tax.md), [CRM/ERP](./crm-erp-compliance.md), [SEO/Landing](./seo-landing-page.md), [WCAG 2.2 AA](./accessibility-wcag.md).
- [ ] Custom domain DNS, SPF/DKIM/DMARC email authentication (deliverability tested), and branded transactional emails verified.
- [ ] Live smoke transaction executed end-to-end (including refund/void test if billing enabled).
- [ ] Post-launch monitoring owner assigned for first 48 hours of live traffic.
