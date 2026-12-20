# CRM Starter Pack — Operational Checklists

> **Companion:** [./blueprint.md](./blueprint.md) · [CRM Stack Standard](../../stack-standards/domains/crm.md) · [CRM/ERP Compliance Checklist](../../checklists/crm-erp-compliance.md)

---

## 1. Dependency Checklist

- [ ] Runtime versions pinned (Node.js >= 22 LTS + pnpm >= 9, PostgreSQL 16/17, Redis 7+).
- [ ] Lockfile committed and CI installs with `--frozen-lockfile`.
- [ ] Schema validator (Zod) enforced on API inputs, custom-field metadata schemas, CSV rows, and OAuth callbacks.
- [ ] HTML/rich-text sanitizer installed for email bodies, notes, and activity descriptions (stored-XSS defense).
- [ ] Phone/email normalization libraries installed (`libphonenumber-js` or equivalent E.164 formatter).
- [ ] Zero dynamic script-eval dependencies in automation rules module.
- [ ] Dependency audit (`pnpm audit` / Dependabot / Renovate) active with zero unresolved critical/high CVEs.
- [ ] External AI skills bound via [registry.json](../../.ai/skills/registry.json) — zero copied skill repos.

---

## 2. Security Checklist

- [ ] Both `tenant_id` AND record visibility scope (`own`, `team`, `territory`, `all`) enforced in SQL, search, timelines, and exports.
- [ ] PostgreSQL RLS enabled using a non-superuser runtime role (`FORCE ROW LEVEL SECURITY` where applicable).
- [ ] Optimistic locking (`If-Match` / `version`) enforced on account, contact, and deal updates.
- [ ] Gmail/Outlook/calendar OAuth refresh tokens encrypted via KMS + AES-256-GCM envelope encryption with minimal scopes and revocation flow.
- [ ] Private synced emails isolated from shared team timelines.
- [ ] CSV imports bounded by file size/row cap and parsed asynchronously; CSV exports neutralize leading `=`, `+`, `-`, `@`, tab, and CR characters.
- [ ] GDPR/CCPA/DPDP controls active: consent timestamp/source, one-click unsubscribe suppression, access JSON export, anonymization erasure retaining anonymized won-deal aggregates.
- [ ] Bulk outbound email enforces verified SPF/DKIM/DMARC domains, per-tenant daily send quotas, and dispatch-time suppression checks.
- [ ] Declarative AST/JSON automation engine rejects arbitrary code evaluation and enforces execution budgets.
- [ ] Rich-text notes and email HTML sanitized before storage and rendering; zero secrets in Git (`gitleaks` clean).
- [ ] Internal operator/impersonation routes strictly excluded from this customer-facing CRM (routed to `admin-crm`).

---

## 3. Performance Checklist

- [ ] Composite index `(tenant_id, owner_id, stage_id, expected_close_date)` active for Kanban boards and rep dashboards.
- [ ] Partial unique indexes `(tenant_id, email_normalized)` and `(tenant_id, domain_normalized)` (`WHERE deleted_at IS NULL`) active for dedupe and threading.
- [ ] Command-palette search uses `pg_trgm` GIN or dedicated tenant-scoped search index with debouncing and ACL filtering.
- [ ] Kanban columns and activity timelines use cursor pagination with server-side column total aggregation.
- [ ] High-row-count account/contact/deal grids virtualized in UI with server-side multi-sort and saved views.
- [ ] Forecast and win/loss dashboards query read replicas with short-TTL tenant-prefixed Redis cache (`t:<tenantId>:...`).
- [ ] CSV imports/exports, deduplication scans, and email sync run in background workers with per-tenant fair scheduling.
- [ ] Critical list/search/forecast queries verified with `EXPLAIN ANALYZE`.

---

## 4. Testing Checklist

- [ ] Cross-tenant AND cross-team (`own` vs. `team` vs. `territory` vs. `all`) isolation matrix tests pass across list, detail, search, timeline, and export endpoints.
- [ ] Concurrent lead conversion tests fire duplicate requests with same and distinct `Idempotency-Key`s; assert exactly one Account/Contact/Deal set.
- [ ] Merge integrity tests merge accounts/contacts carrying deals, notes, and suppression flags; assert zero orphaned FKs, preserved redirects, and strictest opt-out retained.
- [ ] Deal stage tests verify missing `lost_reason_code` rejects, `deal_stage_history` is append-only, and won-deal base amounts stay immutable after FX shifts.
- [ ] CSV security tests confirm formula-injection payloads are neutralized on export and malformed/oversized imports yield row-level error reports.
- [ ] Automation tests verify cyclic or invalid rules terminate within execution budget without code execution.
- [ ] OAuth token encryption, minimal-scope, private-email isolation, and revocation tests pass.
- [ ] GDPR access export and anonymization erasure tests verify PII scrubbed while financial aggregates remain intact.
- [ ] UI E2E tests verify keyboard-accessible Kanban stage moves and all four states (loading, empty, error, success).

---

## 5. Deployment Checklist

- [ ] Expand-contract reversible migrations tested on staging snapshot per [database-migration.md](../../checklists/database-migration.md).
- [ ] Search index mappings created, initial backfill complete, and sync-lag alerting active.
- [ ] OAuth callback URLs, KMS keys, and verified sending domain records (SPF/DKIM/DMARC) configured per environment.
- [ ] Async worker queues (CSV, email sync, automations, webhooks) deployed with retry/DLQ alerts and fair-scheduling limits.
- [ ] Hardened non-root containers, health/readiness probes, and TLS/CSP/HSTS headers verified per [docker/security-hardening.md](../../docker/security-hardening.md).
- [ ] Structured JSON logging active with PII/OAuth-token redaction and correlation IDs.
- [ ] Backup/restore and PITR drill passed per [disaster-recovery.md](../../checklists/disaster-recovery.md).

---

## 6. Documentation Checklist

- [ ] `README.md` accurately documents stack, quickstart, env setup, and `admin-crm` boundary.
- [ ] OpenAPI 3.1 contract matches `/api/v1/` routes, `Idempotency-Key`, `If-Match`, and RFC 9457 errors.
- [ ] ADRs recorded for search engine selection, custom-field metadata schema limits, FX snapshot policy, and GDPR anonymization rules.
- [ ] Runbooks published for GDPR erasure/export requests, OAuth token revocation incidents, search index re-sync, and CSV import failures.
- [ ] `.env.example` contains placeholder-only keys covering DB, Redis, OAuth, KMS, SMTP, and search.
- [ ] `.ai/memory/project-standards.md` maintained with repo-specific rules and verification commands.

---

## 7. Definition of Done Checklist

- [ ] All acceptance criteria and CRM invariants (isolation, atomic convert, lossless merge, FX snapshots, suppression) satisfied.
- [ ] Lint, format, typecheck, unit, isolation/integration, E2E, security scan, and production build all pass cleanly in CI.
- [ ] PR approved (including `CODEOWNERS` for `shared/authz/`, `migrations/`, `integrations/`, and GDPR flows).
- [ ] Accessibility verified (WCAG 2.2 AA contrast, focus rings, keyboard Kanban alternative to drag-and-drop).
- [ ] Diff is minimal and clean — zero stray logs, secrets, debug fixtures, or unrelated lockfile churn.
- [ ] Docs, OpenAPI contract, ADRs, and runbooks updated in the same PR.
