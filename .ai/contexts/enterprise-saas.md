# Context Loader: Enterprise SaaS (CRM / ERP / Billing / Ledger)

> **Purpose:** Compact, high-signal AI context loader for multi-tenant B2B business applications handling revenue, customers, inventory, or accounting data.  
> **Companion:** [../memory/domain-glossary.md](../memory/domain-glossary.md), [../memory/security-baseline.md](../memory/security-baseline.md), [../rules/security.md](../rules/security.md), [../rules/database.md](../rules/database.md), [../rules/api.md](../rules/api.md).

---

## Active Invariants (Always Enforce)

- **Multi-Tenant Defense-in-Depth:** Authenticated `tenantId` injected from server session (never client body/query). Every DB query, composite index, RLS policy (`FORCE ROW LEVEL SECURITY`), cache key (`t:${tenantId}:...`), queue job payload, and S3 key prefix (`tenants/${tenantId}/...`) is tenant-scoped. Mask foreign-tenant IDs with `404`.
- **Fine-Grained RBAC/ABAC:** Explicit permission strings (`<domain>:<resource>:<action>`, e.g., `crm:deal:export`, `billing:invoice:void`). Deny by default.
- **Financial & Ledger Correctness:** Integer minor units or `NUMERIC(19,4)` strictly (never floats). Tax rates in basis points (`int`) or decimal. Double-entry balanced postings (`SUM(debits) === SUM(credits)`) inside one ACID transaction. Posted invoices/journal entries/stock ledger rows are **immutable** — fix mistakes with credit notes / reversing entries.
- **Concurrency & Idempotency:** Mandatory `Idempotency-Key` on payment charges, refunds, invoice posting, and order placement. Optimistic `version` / `ETag` concurrency control on editable CRM/ERP records. Atomic conditional SQL updates for inventory reservations.
- **Auditability & Outbox:** Append-only `audit_logs` capturing actor, tenant, action, target, IP, `traceId`, timestamp, and redacted diff metadata for every privileged/financial mutation. Publish webhooks/emails via transactional outbox (never inside open DB transactions).
- **Enterprise UX:** Keyboard-friendly high-density tables (virtualized past 100 rows), `tabular-nums` right-aligned money, server-side cursor pagination, safe CSV export (formula-injection neutralization), clear confirmation dialogs for irreversible actions.

---

## Pre-Finish Verification

- Automated tests prove: Tenant A ↔ Tenant B isolation across read/update/delete/export, RBAC denial (`403`), parallel double-submit idempotency, balanced ledger invariant, zero float math, and audit log emission.
- Expand-contract check confirms migration safety against live production traffic.
