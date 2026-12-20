# Billing Software Starter Pack — Operational Checklists

> **Companion:** [./blueprint.md](./blueprint.md) · [Billing Stack Standard](../../stack-standards/domains/billing.md) · [Billing / PCI / Tax Checklist](../../checklists/billing-pci-tax.md)

---

## 1. Dependency Checklist

- [ ] Runtime versions pinned (Node.js >= 22 LTS + pnpm >= 9, PostgreSQL 16/17, Redis 7+); lockfile frozen in CI.
- [ ] Pure `bigint` / fixed-decimal math helpers used (zero float-based currency packages).
- [ ] Payment and tax SDKs isolated strictly inside `infrastructure/` adapter packages behind domain ports.
- [ ] Schema validator (Zod) active on API payloads, webhooks, tax responses, and environment configuration.
- [ ] PDF / UBL XML generator runs inside isolated async workers with patched runtime libraries.
- [ ] Dependency audit (`pnpm audit` / Dependabot / Renovate) active with zero unresolved critical/high CVEs.
- [ ] External AI skills bound via [registry.json](../../.ai/skills/registry.json) — zero copied skill repos.

---

## 2. Security Checklist

- [ ] PCI DSS SAQ-A verified: zero raw card PAN, CVV, or track data enters backend APIs, DTOs, databases, logs, APM, or error trackers.
- [ ] Raw-body HMAC webhook signature verification uses constant-time comparison and rejects timestamps older than `<= 5 min`.
- [ ] Unique `(provider, provider_event_id)` DB inbox table deduplicates webhooks and handles out-of-order timestamps/versions.
- [ ] Runtime DB role verified to lack `UPDATE` and `DELETE` grants on `journal_entries`, `journal_lines`, and finalized immutable document tables.
- [ ] Deferred PostgreSQL constraint trigger verified active (`SUM(debits) === SUM(credits)` per currency, >= 2 lines).
- [ ] Checkout and subscription routes ignore client-supplied prices/totals/discounts; all totals derived server-side from immutable price versions.
- [ ] `Idempotency-Key` required and deterministically forwarded to payment gateways on charges, refunds, issuance, credit notes, and subscription mutations.
- [ ] Closed fiscal period guard rejects back-dated journal postings atomically.
- [ ] Billing routes restricted server-side to authorized tenant `billing_admin`/`owner` roles with RLS isolation.
- [ ] Structured logs redact payment payloads, billing addresses, tax IDs, API keys, and webhook secrets; `gitleaks` clean.
- [ ] Full [billing-pci-tax.md](../../checklists/billing-pci-tax.md) and [owasp-asvs.md](../../checklists/owasp-asvs.md) verified.

---

## 3. Performance Checklist

- [ ] Composite indexes active on `(tenant_id, status, due_date)`, `(tenant_id, subscription_id, period_start)`, and `(provider, provider_event_id)`.
- [ ] Entitlement checks and balance-due allocations read strictly from Primary DB; revenue/MRR/aging dashboards hit read replicas.
- [ ] Metered usage events ingest idempotently and batch-aggregate into period rollup rows before billing runs.
- [ ] Webhook HTTP handler commits verified event to inbox and returns `200 OK` fast; PDF, tax filing, email, and dunning run asynchronously.
- [ ] JSON API responses serialize integer minor units as exact strings (preventing JS `Number` precision loss).
- [ ] Critical invoice issuance, reconciliation, and aging queries validated with `EXPLAIN ANALYZE`.

---

## 4. Testing Checklist

- [ ] Property-based math tests verify largest-remainder rounding, multi-line discounts, tax splits, and proration never create/lose a minor unit.
- [ ] Ledger balance tests cover issuance, partial/full payment, gateway fee split, deferred revenue recognition, refund, credit note, dispute, and write-off.
- [ ] Negative DB test confirms attempting to commit an unbalanced journal entry or `UPDATE`/`DELETE` a posted row fails.
- [ ] Webhook adversarial tests cover invalid signature, expired timestamp, duplicate replay (`200` no-op), and out-of-order events.
- [ ] Concurrency tests fire parallel payments against one invoice; assert zero over-allocation (`allocated <= balance_due_minor`).
- [ ] Snapshot immutability tests edit customer address/tax ID and price after issuance; assert issued invoice record and PDF remain unchanged.
- [ ] Gapless numbering concurrency tests issue parallel invoices; assert zero duplicate or missing numbers per fiscal year.
- [ ] Dunning tests verify retry cadence, escalating notices, read-only grace mode, and automatic recovery upon successful payment.
- [ ] Multi-tenant and billing-role authorization isolation tests pass across every endpoint.

---

## 5. Deployment Checklist

- [ ] Expand-contract reversible migrations (including triggers and least-privilege grants) verified on staging per [database-migration.md](../../checklists/database-migration.md).
- [ ] Gapless `invoice_sequences` counters seeded and load-tested per legal entity/jurisdiction.
- [ ] Webhook signing secrets configured via secret manager with documented dual-secret rotation runbook.
- [ ] WORM / Object-Lock archival bucket verified for statutory PDF and e-invoice XML retention (7–10 yrs or jurisdiction mandate).
- [ ] Daily automated payout-vs-ledger reconciliation job and daily trial-balance invariant monitor active and paging on non-zero variance.
- [ ] Dunning retry scheduler, grace-period banner UX, and failed-payment email delivery verified in staging.
- [ ] Hardened non-root containers, health/readiness probes, and TLS/HSTS headers verified per [docker/security-hardening.md](../../docker/security-hardening.md).
- [ ] Backup/restore and PITR drill passed per [disaster-recovery.md](../../checklists/disaster-recovery.md).

---

## 6. Documentation Checklist

- [ ] `README.md` documents stack, quickstart, sandbox-only env setup, and accounting invariants.
- [ ] OpenAPI 3.1 contract documents string-encoded minor units, `Idempotency-Key`, proration preview endpoints, and RFC 9457 error payloads.
- [ ] ADRs recorded for ISO-4217 rounding rules, tax nexus/e-invoice provider, dunning schedule, and WORM retention policy.
- [ ] Runbooks published for payout reconciliation variance, webhook replay/dead-letter handling, secret rotation, and fiscal period close.
- [ ] `.env.example` contains placeholder-only sandbox/config keys with zero real secrets.
- [ ] `.ai/memory/project-standards.md` maintained with project-specific invariants and verification commands.

---

## 7. Definition of Done Checklist

- [ ] Every financial mutation specifies balanced `DR`/`CR` legs, idempotency derivation, reversal path, and reconciliation impact.
- [ ] Zero floating-point math, zero mutable posted records, zero raw PAN/CVV anywhere.
- [ ] Lint, format, typecheck, property/unit, integration, concurrency, webhook replay, security scan, and build all pass in CI.
- [ ] PR approved (2 approvals including `CODEOWNERS` for `ledger/`, `payments/`, `invoicing/`, `tax/`, and `migrations/`).
- [ ] [billing-pci-tax.md](../../checklists/billing-pci-tax.md), [owasp-asvs.md](../../checklists/owasp-asvs.md), and [production-launch.md](../../checklists/production-launch.md) signed off.
- [ ] Diff inspected: minimal, scoped, zero stray logs/secrets/test cards/unrelated lockfile churn.
- [ ] Docs, OpenAPI specs, ADRs, and runbooks updated in the same PR.
