# ERP Starter Pack — Operational Checklists

> **Companion:** [./blueprint.md](./blueprint.md) · [ERP Stack Standard](../../stack-standards/domains/erp.md) · [CRM/ERP Compliance Checklist](../../checklists/crm-erp-compliance.md)

---

## 1. Dependency Checklist

- [ ] Runtime versions pinned and verified (Node.js >= 22 LTS + pnpm >= 9, or PHP >= 8.3; PostgreSQL 16/17; Redis 7+).
- [ ] Lockfile (`pnpm-lock.yaml` / `composer.lock`) committed, reproducible (`--frozen-lockfile`), and free of unexplained churn.
- [ ] Decimal/arbitrary-precision library chosen for quantity, UoM, FIFO/WAC, and tax math (zero float-based helpers).
- [ ] Schema validation library (Zod / FormRequest / DTO validator) installed at every external boundary.
- [ ] PDF/barcode generation dependencies run isolated inside worker processes with patched runtime versions.
- [ ] Dependency audit (`pnpm audit` / `composer audit` / Dependabot / Renovate) active with zero unresolved critical/high CVEs.
- [ ] Licenses audited for commercial ERP compatibility; zero unmaintained or hallucinated packages.
- [ ] External AI skills referenced via [registry.json](../../.ai/skills/registry.json) — zero third-party skill repos vendored.

---

## 2. Security Checklist

- [ ] Multi-tenant and `legal_entity_id` isolation enforced on every table, query, cache key, queue payload, and object-storage path.
- [ ] PostgreSQL Row-Level Security (RLS) active using a non-superuser runtime role (`FORCE ROW LEVEL SECURITY` where applicable).
- [ ] Runtime DB role verified to lack `UPDATE` and `DELETE` grants on `stock_ledger_entries`, `approval_decisions`, and posted GL tables.
- [ ] Segregation of Duties (SoD) enforced server-side: PO creator cannot self-approve above threshold; GRN receiver cannot approve matching payout.
- [ ] Three-way match variance gate blocks vendor bill auto-approval outside configured tolerances and routes to exception review.
- [ ] Warehouse/branch ABAC restricts operators strictly to assigned locations for mutations and report exports.
- [ ] `Idempotency-Key` and unique source-document constraints protect GRN posting, reservations, shipments, and adjustments.
- [ ] Fiscal period lock enforced atomically against the document's accounting date.
- [ ] PO/GRN/QC attachments validated by MIME/size/content signature and served only via short-lived signed URLs from private storage.
- [ ] Zero secrets in Git (`gitleaks` clean); all credentials/keys loaded from secret manager with rotation plan.
- [ ] Full [owasp-asvs.md](../../checklists/owasp-asvs.md) and [owasp-api-top10.md](../../.ai/security/owasp-api-top10.md) baseline verified (auth, CSRF, headers, structured audit log redaction).

---

## 3. Performance Checklist

- [ ] Composite indexes active on `(tenant_id, item_id, location_id)`, `(tenant_id, status, created_at)`, and `(tenant_id, source_doc_type, source_doc_id)`.
- [ ] Deterministic sorted SKU lock ordering `(item_id, location_id, lot_id)` verified to minimize lock contention and eliminate AB/BA deadlocks.
- [ ] Connection pooling configured in transaction mode with explicit `statement_timeout` and `lock_timeout` limits.
- [ ] Inventory valuation, aging, slow-mover, and BOM explosion reports served from read replicas or materialized views (cycle-guarded recursive CTEs).
- [ ] Ledger histories, order lists, and audit trails use cursor pagination (zero unbounded `SELECT *`).
- [ ] Dense ERP line-item grids and pick-lists virtualized in UI with keyboard/barcode HID responsiveness.
- [ ] PO/GRN PDF rendering, barcode label batches, FIFO recalculations, and cycle-count jobs offloaded to async workers with dead-letter queues.
- [ ] Critical queries verified with `EXPLAIN ANALYZE` against production-scale row counts.

---

## 4. Testing Checklist

- [ ] Unit tests cover UoM conversions, FIFO/WAC costing layers, fixed-decimal rounding, 3-way match tolerances, and state-machine transitions.
- [ ] Concurrency race tests fire parallel reservations/shipments against the final available unit; assert zero negative stock and zero double allocation.
- [ ] Deadlock resistance tests submit overlapping multi-SKU orders in reversed line order; assert zero persistent deadlocks.
- [ ] Property-based ledger reconciliation tests run randomized receipts, transfers, shipments, returns, and adjustments; assert `SUM(stock_ledger_entries) === inventory_balances`.
- [ ] Segregation of Duties tests verify creator self-approval and receiver payout approval return `403`.
- [ ] Fiscal period lock tests verify back-dated postings into closed periods fail atomically with zero partial writes.
- [ ] Idempotency replay tests verify duplicate GRN/shipment/adjustment requests post exactly once.
- [ ] Cross-tenant and cross-warehouse authorization isolation tests pass across all HTTP routes, exports, and workers.
- [ ] Lot/serial traceability tests verify FEFO picking order and full forward/backward recall lookup.
- [ ] UI E2E tests verify loading, empty, error, and success states plus keyboard/barcode workflows.

---

## 5. Deployment Checklist

- [ ] Expand-contract reversible migrations verified on staging copy of production-sized data per [database-migration.md](../../checklists/database-migration.md).
- [ ] Gapless fiscal sequence counters seeded and load-tested for concurrent PO/GRN/shipment issuance.
- [ ] Fiscal period calendar initialized with lock dates and automated period-close runbook.
- [ ] Daily balance-vs-ledger reconciliation job scheduled with alerting on any non-zero variance.
- [ ] Hardened non-root containers, read-only rootfs where possible, health/readiness probes, and graceful shutdown verified per [docker/security-hardening.md](../../docker/security-hardening.md).
- [ ] Async PDF/label/reconciliation worker queues monitored for depth, latency, retry rates, and DLQ spikes.
- [ ] Structured JSON logs carry `requestId`/`traceId`, redact PII/secrets, and flow to centralized observability with SLO alerts.
- [ ] Backup/restore and Point-in-Time Recovery (PITR) drill passed per [disaster-recovery.md](../../checklists/disaster-recovery.md).
- [ ] Rollback procedure tested (app rollback + expand-contract DB compatibility).

---

## 6. Documentation Checklist

- [ ] `README.md` updated with accurate stack, quickstart, env setup, and cross-references.
- [ ] OpenAPI 3.1 contract matches deployed `/api/v1/` routes, idempotency headers, and RFC 9457 error codes.
- [ ] ADRs recorded for costing method (FIFO vs. WAC), backorder policy, 3-way match tolerances, and fiscal calendar rules.
- [ ] Runbooks published for fiscal period close/reopen, stock shrinkage reconciliation, lot/serial recall, and stuck outbox/DLQ replay.
- [ ] Database schema doc reflects composite keys, append-only grants, indexes, and retention policy.
- [ ] `.env.example` lists every required and optional environment variable using placeholder values only.
- [ ] `.ai/memory/project-standards.md` kept current with project-specific invariants and verification commands.

---

## 7. Definition of Done Checklist

- [ ] All acceptance criteria and documented ERP domain invariants satisfied without shortcuts.
- [ ] Zero floating-point math, zero direct balance mutations, zero hard deletes of posted documents.
- [ ] Lint, format, typecheck/static analysis, unit, integration, concurrency, security scan, and production build all pass cleanly in CI.
- [ ] PR reviewed and approved (2 approvals including `CODEOWNERS` for `migrations/`, `accounting/`, `inventory/`, and `shared/approvals/`).
- [ ] [crm-erp-compliance.md](../../checklists/crm-erp-compliance.md), [owasp-asvs.md](../../checklists/owasp-asvs.md), and [production-launch.md](../../checklists/production-launch.md) signed off for release-critical changes.
- [ ] Diff inspected: minimal, scoped, zero stray logs/secrets/dead code/unrelated lockfile churn.
- [ ] Documentation, OpenAPI specs, ADRs, and runbooks updated in the same PR.
