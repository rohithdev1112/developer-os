# Stack Blueprint: Cross-Engine SQL Patterns & Discipline

> **Purpose:** Portable relational SQL engineering patterns applicable across PostgreSQL 16/17 and MySQL 8.x for SaaS, CRM, ERP, and Billing workloads.  
> **Engine specifics:** [postgresql.md](./postgresql.md) | [mysql.md](./mysql.md) | **Rules:** [../rules/database.md](../rules/database.md).

---

## 1. Keyset (Cursor) Pagination Pattern

Never use deep `OFFSET` on large transactional tables. Sort deterministically with a unique tie-breaker (`id`):

```sql
-- Page 1
SELECT id, invoice_number, status, total_minor, created_at
FROM invoices
WHERE tenant_id = :tenant_id
ORDER BY created_at DESC, id DESC
LIMIT :limit_plus_one;

-- Subsequent pages using tuple comparison (index seek, O(log N))
SELECT id, invoice_number, status, total_minor, created_at
FROM invoices
WHERE tenant_id = :tenant_id
  AND (created_at, id) < (:cursor_created_at, :cursor_id)
ORDER BY created_at DESC, id DESC
LIMIT :limit_plus_one;
```

---

## 2. Atomic Conditional Inventory / Balance Update (Zero Race Conditions)

Never read-check-write in application memory:

```sql
-- SAFE: atomic conditional decrement inside transaction
UPDATE inventory_balances
SET quantity_on_hand = quantity_on_hand - :qty,
    version = version + 1,
    updated_at = CURRENT_TIMESTAMP
WHERE tenant_id = :tenant_id
  AND warehouse_id = :warehouse_id
  AND sku_id = :sku_id
  AND quantity_on_hand >= :qty;
-- Check affected rows: if 0 -> throw InsufficientStockError (409 Conflict)
```

---

## 3. Optimistic Concurrency Control (Lost-Update Prevention)

```sql
UPDATE deals
SET stage = :next_stage,
    amount_minor = :amount_minor,
    version = version + 1,
    updated_at = CURRENT_TIMESTAMP
WHERE tenant_id = :tenant_id
  AND id = :deal_id
  AND version = :expected_version;
-- Affected rows === 0 -> either not found (404) or stale version conflict (409/412)
```

---

## 4. Transactional Outbox Pattern

Write domain state + outbox event in **one** ACID transaction. A background worker polls pending rows (PG: `FOR UPDATE SKIP LOCKED`), publishes to broker/webhook, and marks `published_at`.

```sql
CREATE TABLE outbox_events (
  id              UUID PRIMARY KEY,
  tenant_id       UUID NOT NULL,
  event_type      TEXT NOT NULL,
  aggregate_type  TEXT NOT NULL,
  aggregate_id    UUID NOT NULL,
  payload         JSONB NOT NULL,
  occurred_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  published_at    TIMESTAMPTZ,
  attempts        INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX idx_outbox_pending ON outbox_events (occurred_at) WHERE published_at IS NULL;
```

---

## 5. Double-Entry Ledger Invariant

Every financial posting writes 1 `journal_entries` header + `>= 2` immutable `journal_lines` (`debit_minor >= 0`, `credit_minor >= 0`, `XOR` non-zero check per line) inside one transaction verifying `SUM(debit_minor) = SUM(credit_minor)` before commit.

---

## 6. SQL Anti-Patterns (`MUST NOT`)
- `WHERE LOWER(email) = $1` without matching functional index (causes seq scan).
- `WHERE DATE(created_at) = '2026-12-20'` (non-sargable; kills index usage) → use half-open range `created_at >= '2026-12-20T00:00:00Z' AND created_at < '2026-12-21T00:00:00Z'`.
- `NOT IN (SELECT ...)` when subquery can return `NULL` (returns zero rows!) → use `NOT EXISTS`.
- Missing `ORDER BY` on paginated queries (non-deterministic duplicates/skips across pages).
