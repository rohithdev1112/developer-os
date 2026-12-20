# CRM & ERP Enterprise Compliance Checklist

Domain-specific integrity, auditability, privacy, and authorization gate for B2B CRM and ERP releases.

> Reference blueprints: [CRM Architecture](../architecture/crm-architecture.md) · [ERP Architecture](../architecture/erp-architecture.md).

---

## Multi-Tenancy & Record-Level Access `[BLOCKER]`

- [ ] Every CRM/ERP table enforces `tenant_id NOT NULL`, composite FKs `(tenant_id, parent_id)`, and PostgreSQL `FORCE ROW LEVEL SECURITY`.
- [ ] Record visibility scopes (`own`, `team`, `territory`, `tenant`) applied inside **SQL queries**, never filtered in memory after fetch.
- [ ] Negative tests confirm cross-tenant and cross-territory reads/mutations/exports are blocked (`403`/`404`).
- [ ] Sensitive field masking (tax ID, national ID, personal phone, margin/cost price) enforced server-side by role.

## Document Immutability, Approvals & Audit `[BLOCKER]`

- [ ] Posted ERP documents (PO, GRN, Delivery Note, Invoice, Vendor Bill, Stock Adjustment) are **immutable**—corrections require reversal/credit/adjustment documents with linkage.
- [ ] Sequential gap-free numbering (where legally required) allocated with locked per-`(tenant, legal_entity, doc_type, fiscal_year)` counter—never `MAX(id)+1`.
- [ ] Closed fiscal periods reject backdated postings unless reopened through dual-approval audited workflow.
- [ ] Segregation of Duties (SoD) enforced: document creator cannot serve as final approver above configured thresholds.
- [ ] 3-way match (PO vs GRN vs Vendor Bill) variance tolerance enforced before AP posting.
- [ ] Immutable audit trail records actor, tenant, timestamp, action, document ID, and redacted before/after snapshot hash for approvals, merges, exports, and permission changes.

## Inventory & Precision Integrity `[BLOCKER]`

- [ ] Inventory tracked via append-only `inventory_movements` ledger; balances updated atomically inside DB tx with deterministic `FOR UPDATE` lock order.
- [ ] Negative stock prevented unless warehouse explicitly permits backorders.
- [ ] Quantities, unit costs, FX rates, and taxes stored in exact fixed-precision `NUMERIC` or integer minor units (zero floats).
- [ ] Historical outbound movements snapshot `unit_cost_snapshot` so later POs never retroactively rewrite COGS.

## Bulk Ops, Exports & Privacy (GDPR) `[HIGH]`

- [ ] Bulk CSV imports validate rows asynchronously via strict schema, enforce dry-run/error report, dedup safely, and guard against CSV formula injection (`=`, `+`, `-`, `@` escaped on export).
- [ ] Bulk exports require explicit `export` permission, rate limit, max row cap, and immutable audit log entry.
- [ ] Lead/contact merge runs inside one ACID tx, preserves child activities/deals, and leaves tombstone redirect record.
- [ ] GDPR data export & right-to-erasure workflows scrub PII across primary tables, timelines, and search projections while retaining anonymized legally mandated financial records.
- [ ] Email/calendar OAuth sync tokens envelope-encrypted with KMS; unsubscribe/suppression flags honored.
