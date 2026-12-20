# Domain Blueprint: Modular Enterprise ERP Platform

> **Core Modules:** Master Data (Items, Vendors, Customers, Warehouses), Procurement (PO/GRN), Sales Orders, Inventory Ledger, Approvals, Invoicing/GL Integration  
> **Architecture:** Modular monolith with clear bounded contexts and transactional outbox between modules  
> **Financial & Quantity Precision:** Integer minor units (`BIGINT`) for money; fixed-scale `NUMERIC(19, 4)` for quantities/unit costs — never floats

---

## 1. Non-Negotiable ERP Invariants

1. **Inventory is an append-only ledger**, never a bare mutable `quantity` column alone.
   - `stock_movements` records every receipt (`+`), issue (`-`), transfer (`-`/`+`), and adjustment with source document reference.
   - Current on-hand balances are materialized/updated atomically inside the same DB transaction (`SELECT ... FOR UPDATE` or serializable guard) with `CHECK (on_hand_qty >= 0)` when negative stock is disallowed.
2. **Document Numbering:** Sequential gap-free fiscal numbers (e.g., `PO-2026-000123`, `INV-2026-004501`) allocated per `(tenant_id, fiscal_year, doc_type)` inside the posting transaction.
3. **Immutable Posted Documents:** Approved/posted POs, GRNs, invoices, and stock movements cannot be edited or deleted — corrections require credit notes, returns, or reversing entries.
4. **Separation of Duties (SoD):** Creator of a PO/expense/journal entry cannot approve their own record above configured monetary thresholds.

---

## 2. State Machine & Approval Workflow

```text
draft ──(submit)──▶ pending_approval ──(approve)──▶ approved ──(post)──▶ posted ──(close)──▶ closed
   │                       │
   └──(cancel)──▶ cancelled ◀──(reject -> revise to draft)
```

- Every transition verifies: current status + optimistic `version` + actor role + SoD rule + tenant scope.
- Store approval snapshot (policy version, approver ID, timestamp, reason) immutably.

---

## 3. Concurrency, Scale & Reporting

- Use `Idempotency-Key` on goods receipts, stock transfers, order submissions, and invoice postings.
- Offload heavy exports, PDF generation, MRP runs, and month-end closes to background workers with progress tracking and retry safety.
- Serve analytical dashboards from read replicas or incrementally refreshed summary tables so OLTP locking stays low.

---

## 4. Audit & Compliance

- Append-only `audit_logs` capturing `tenantId`, `actorId`, `role`, `documentType`, `documentId`, `action`, `requestId`, `ipHash`, and redacted before/after snapshot.
- Configurable fiscal-period close lock preventing backdated postings into closed periods.
- Daily automated backups with periodic point-in-time recovery (PITR) restore drills.
