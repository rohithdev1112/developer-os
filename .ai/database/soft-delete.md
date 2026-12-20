# Soft-Delete Standards & Tradeoffs

> **Scope:** Decision framework, PostgreSQL/MySQL/MongoDB implementation patterns, unique-constraint pitfalls, cascade rules, and GDPR interactions for soft deletion (`deleted_at`).  
> **Anti-Pattern Warning:** Do **not** blindly add `deleted_at` to every table. Soft deletes break standard foreign keys, complicate unique constraints, degrade index efficiency, bloat tables, and violate GDPR right-to-erasure if left unpurged.

---

## 1. Decision Matrix: Soft Delete vs. Hard Delete vs. Status vs. Archive

| Record Category | Recommended Strategy | Why |
|---|---|---|
| **Posted financial records** (invoices, ledger entries, payments) | **Immutable status** (`'void'`, reversal entry) — **NEVER delete** | Legal/tax retention (7–10 years); audit completeness |
| **User-facing recoverable entities** (CRM contacts, projects, docs, drafts) | **Soft delete (`deleted_at TIMESTAMPTZ`)** + purge timer (30–90d) | Supports "Trash / Undo" and accidental deletion recovery |
| **Ephemeral operational data** (sessions, OTPs, caches, rate limits) | **Hard delete / TTL** | Zero recovery value; keeps hot indexes tiny |
| **Join / mapping rows** (`user_roles`, `project_tags`) | **Hard delete** (log change in audit table if needed) | Soft-deleted join rows cause ugly bugs & orphan uniqueness conflicts |
| **PII subject to GDPR erasure** | **Hard delete or crypto-shred / anonymize** | Keeping PII under `deleted_at` does NOT satisfy GDPR erasure! |
| **High-volume historical logs** | **Partition drop** (`DROP TABLE ..._y2024m01`) | Instant, zero bloat, zero vacuum pressure |

---

## 2. Canonical Schema Pattern (PostgreSQL 16/17)

Use **`deleted_at TIMESTAMPTZ NULL`** (plus optional `deleted_by_user_id UUID NULL`), **never** a bare `is_deleted BOOLEAN` (loses timestamp needed for purge SLAs and debugging).

```sql
CREATE TABLE crm.contacts (
  id                 UUID        NOT NULL,
  tenant_id          UUID        NOT NULL,
  email              TEXT        NOT NULL,
  full_name          TEXT        NOT NULL,
  created_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at         TIMESTAMPTZ,
  deleted_by_user_id UUID,

  CONSTRAINT pk_contacts PRIMARY KEY (id),
  CONSTRAINT uq_contacts__tenant_id_id UNIQUE (tenant_id, id)
);

-- 1. Partial UNIQUE index so deleted email can be re-registered!
CREATE UNIQUE INDEX uq_contacts__tenant_email_active
  ON crm.contacts (tenant_id, lower(email))
  WHERE deleted_at IS NULL;

-- 2. Partial B-tree index keeps active hot index small even if 70% of rows are archived
CREATE INDEX idx_contacts__tenant_created_active
  ON crm.contacts (tenant_id, created_at DESC)
  WHERE deleted_at IS NULL;

-- 3. Purge job index (only indexes deleted rows — tiny!)
CREATE INDEX idx_contacts__deleted_at
  ON crm.contacts (deleted_at)
  WHERE deleted_at IS NOT NULL;
```

### Query Discipline
- **Do NOT rely on implicit ORM global scopes without extreme care** — admin/billing/audit/export queries often forget to bypass them, or raw SQL forgets to apply `AND deleted_at IS NULL`.
- Consider exposing an active view `v_active_contacts WITH (security_invoker = true)` or explicit repository methods (`findActiveById`, `findIncludingDeletedById`).
- **PostgreSQL RLS option:** Only put `deleted_at IS NULL` in RLS if *no* query on `app_runtime` should ever see trash/restore records — otherwise keep RLS strictly for `tenant_id` isolation so Trash/Restore UIs work cleanly without toggling policies!

---

## 3. MySQL 8.x Soft-Delete Unique Constraint Trap

MySQL **does not support partial indexes** (`WHERE deleted_at IS NULL`), and `NULL != NULL` in MySQL unique indexes allows *infinite* active duplicates if you naively put `UNIQUE (tenant_id, email, deleted_at)`!

**Safe MySQL 8.x solution — Virtual Generated Column:**
```sql
ALTER TABLE contacts
  ADD COLUMN active_marker TINYINT
    GENERATED ALWAYS AS (IF(deleted_at IS NULL, 1, NULL)) VIRTUAL,
  ADD UNIQUE KEY uq_contacts__tenant_email_active (tenant_id, email, active_marker);
```
- When `deleted_at IS NULL`, `active_marker = 1` -> duplicate active emails **rejected**!
- When `deleted_at IS NOT NULL`, `active_marker = NULL` -> multiple historical deleted rows allowed without conflict!

---

## 4. MongoDB 7+ Soft-Delete Pattern

```javascript
db.contacts.createIndex(
  { tenantId: 1, emailNormalized: 1 },
  {
    name: "uq_tenant_email_active",
    unique: true,
    partialFilterExpression: { deletedAt: { $type: "null" } }
  }
);
```
> Note: Use `$type: "null"` (or explicitly always write `deletedAt: null` on insert) so partial unique behavior matches PostgreSQL deterministically.

---

## 5. Cascading & Referential Integrity Rules

- **Database `ON DELETE CASCADE` never fires on `UPDATE ... SET deleted_at = now()`!**
- Decide explicitly per child relationship:
  1. **Independent history** (e.g., `invoices` belonging to soft-deleted `customer`): keep `invoices` untouched and readable; display `"Customer (Deleted)"` in UI.
  2. **Owned children** (e.g., soft-deleting a `project` hides its `tasks`): either filter via join/status OR update children atomically in the **same transaction** with a shared `deletion_batch_id` so Undo/Restore doesn't accidentally resurrect previously individually deleted tasks!
- **Never** hard-delete a parent referenced by retained financial records; enforce `ON DELETE RESTRICT` at DB layer.

---

## 6. Hard-Purge & GDPR Compliance Lifecycle

Every soft-deletable table must document its **retention SLA** (e.g., `30 days` in Trash, then hard-purge or archive to cold encrypted storage):
- Run a daily chunked purge job (`LIMIT 1000` per batch) deleting rows where `deleted_at < now() - interval '30 days'` (except rows under legal hold).
- For **immediate GDPR erasure requests**, bypass the 30-day Trash delay and follow [data-retention-gdpr.md](./data-retention-gdpr.md).
- After large deletes in PostgreSQL, ensure `autovacuum` clears dead tuples and reclaims Visibility Map pages.
