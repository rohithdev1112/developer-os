# Database Schema Design Standards

> **Scope:** Relational (PostgreSQL 16/17, MySQL 8.x) and document modeling principles for production SaaS, CRM, ERP, and billing systems.  
> **Core Principle:** Enforce invariants in the database engine first. Application code changes and gets bypassed by scripts, migrations, and multiple services; constraints never forget.

---

## 1. Primary Key Strategy

| Strategy | Storage | Index Locality | Distributed Gen | Exposure Safe | Recommendation |
|---|---|---|---|---|---|
| `BIGINT GENERATED ALWAYS AS IDENTITY` | 8 bytes | Optimal (monotonic append) | No (single sequence) | No (enumerable) | Internal join tables, high-churn logs, non-exposed tables |
| **UUIDv7** (RFC 9562 time-ordered) | 16 bytes (`UUID` / `BINARY(16)`) | Excellent (MSB timestamp) | Yes | Better (still leaks creation ms) | **Default for tenant-facing/public entities** (generated in app or PG extension/PG18 native) |
| UUIDv4 (random) | 16 bytes | Poor (random B-tree page splits, WAL amplification) | Yes | Yes | Avoid on tables > 5M rows unless necessary |
| `BIGINT` PK + `public_id UUID` | 8 + 16 bytes | Optimal for joins & FKs | Optional | Yes | Best hybrid for massive ERP/billing tables with heavy FK fan-out |

### PostgreSQL 16/17
```sql
-- Internal / high-volume table
CREATE TABLE billing.ledger_postings (
  id BIGINT GENERATED ALWAYS AS IDENTITY,
  CONSTRAINT pk_ledger_postings PRIMARY KEY (id)
);

-- Externally exposed entity (UUIDv7 supplied by application, fallback gen_random_uuid only if needed)
CREATE TABLE core.customers (
  id         UUID        NOT NULL,
  tenant_id  UUID        NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT pk_customers PRIMARY KEY (id),
  CONSTRAINT uq_customers__tenant_id_id UNIQUE (tenant_id, id) -- enables tenant-safe composite FKs
);
```

### MySQL 8.x (InnoDB)
- **Every secondary index stores the PK.** Keep the PK narrow (8-byte `BIGINT UNSIGNED` or 16-byte `BINARY(16)` with `UUID_TO_BIN(uuid, 1)` swap flag for UUIDv1/v7-like locality).
- **Never** use `CHAR(36)` or `VARCHAR(36)` for UUID primary keys in MySQL—it inflates every secondary index and buffer pool footprint by 2.25x–4x.

```sql
CREATE TABLE customers (
  id         BINARY(16)   NOT NULL,
  tenant_id  BINARY(16)   NOT NULL,
  email      VARCHAR(320) NOT NULL,
  created_at DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  CONSTRAINT pk_customers PRIMARY KEY (id),
  CONSTRAINT uq_customers__tenant_id_id UNIQUE (tenant_id, id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
```

---

## 2. Canonical Data Types

| Domain | PostgreSQL 16/17 | MySQL 8.x | Anti-Pattern to Reject |
|---|---|---|---|
| Instant / timestamp | `TIMESTAMPTZ` (always UTC) | `DATETIME(6)` (session `time_zone='+00:00'`) | `TIMESTAMP` without TZ (PG), MySQL `TIMESTAMP` (2038 limit) |
| Calendar date | `DATE` | `DATE` | Storing `'2026-01-15'` as `VARCHAR` or midnight timestamp |
| Money (minor units) | `BIGINT` + `currency_code CHAR(3)` | `BIGINT` + `currency_code CHAR(3)` | `FLOAT`, `DOUBLE`, `REAL`, `MONEY` (locale-dependent!) |
| Money (exact decimal / FX) | `NUMERIC(20, 6)` (rates up to 10dp) | `DECIMAL(20, 6)` | `FLOAT` / `DOUBLE` |
| Strings (unbounded) | `TEXT` + `CHECK (char_length(col) <= N)` | `VARCHAR(N)` or `TEXT` | Arbitrary `VARCHAR(255)` in PG (no perf benefit over `TEXT`) |
| Email | `TEXT` + normalized lowercase + `CHECK` | `VARCHAR(320)` | Case-sensitive unique index on raw email |
| Country / Currency | `CHAR(2)` / `CHAR(3)` + `CHECK (~ '^[A-Z]{2}$')` | `CHAR(2)` / `CHAR(3)` | Free-text `'USA'` / `'United States'` |
| Boolean | `BOOLEAN NOT NULL DEFAULT false` | `TINYINT(1) NOT NULL DEFAULT 0` | `VARCHAR('yes'/'no')`, nullable booleans without tri-state meaning |
| Semi-structured data | `JSONB` (never `JSON` unless exact text order matters) | `JSON` | Storing JSON in `TEXT` |
| IP address | `INET` / `CIDR` | `VARBINARY(16)` (`INET6_ATON`) | `VARCHAR(15)` (breaks IPv6) |
| Ranges / schedules | `TSTZRANGE` / `DATERANGE` + GiST exclusion | `(starts_at, ends_at)` + `CHECK (ends_at > starts_at)` | Unconstrained start/end allowing overlaps |
| Finite state / enum | `TEXT` + `CHECK (status IN (...))` or lookup FK | `VARCHAR(32)` + `CHECK` or lookup table | Native PG `ENUM` for fast-changing lists (cannot easily drop/rename values) |

> **Why `TEXT + CHECK` beats PG `ENUM` for evolving domains:** Adding an enum value requires careful migration ordering (cannot use newly added enum value in the same transaction in some older flows); removing or renaming requires type recreation. `TEXT + CHECK` allows safe `NOT VALID` -> `VALIDATE CONSTRAINT` transitions.

---

## 3. Tenant-Safe Foreign Keys (Preventing Cross-Tenant Leaks)

In multi-tenant systems, a single-column FK `REFERENCES customers(id)` does **not** prevent Tenant A's invoice from referencing Tenant B's customer ID. Use **composite foreign keys** including `tenant_id`.

```sql
CREATE TABLE billing.invoices (
  id             UUID        NOT NULL,
  tenant_id      UUID        NOT NULL,
  customer_id    UUID        NOT NULL,
  invoice_number TEXT        NOT NULL,
  currency_code  CHAR(3)     NOT NULL,
  status         TEXT        NOT NULL DEFAULT 'draft',
  subtotal_minor BIGINT      NOT NULL DEFAULT 0,
  tax_minor      BIGINT      NOT NULL DEFAULT 0,
  total_minor    BIGINT      NOT NULL DEFAULT 0,
  due_date       DATE        NOT NULL,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at     TIMESTAMPTZ NOT NULL DEFAULT now(),

  CONSTRAINT pk_invoices PRIMARY KEY (id),
  CONSTRAINT uq_invoices__tenant_id_id UNIQUE (tenant_id, id),
  CONSTRAINT uq_invoices__tenant_id_number UNIQUE (tenant_id, invoice_number),

  -- Guarantees customer belongs to the exact same tenant as this invoice
  CONSTRAINT fk_invoices__customer
    FOREIGN KEY (tenant_id, customer_id)
    REFERENCES core.customers (tenant_id, id)
    ON DELETE RESTRICT,

  CONSTRAINT ck_invoices__status
    CHECK (status IN ('draft', 'issued', 'partially_paid', 'paid', 'void', 'uncollectible')),
  CONSTRAINT ck_invoices__currency_iso
    CHECK (currency_code ~ '^[A-Z]{3}$'),
  CONSTRAINT ck_invoices__amounts_non_negative
    CHECK (subtotal_minor >= 0 AND tax_minor >= 0 AND total_minor >= 0),
  CONSTRAINT ck_invoices__total_math
    CHECK (total_minor = subtotal_minor + tax_minor)
);
```

**Foreign key `ON DELETE` rules:**
- `ON DELETE RESTRICT` (default for business records: customers, invoices, orders, ledger accounts).
- `ON DELETE CASCADE` **only** for strictly owned ephemeral child rows (e.g., `draft_line_items`, `user_sessions`, `webhook_delivery_attempts`).
- `ON DELETE SET NULL` when history must survive removal (e.g., `assigned_to_user_id`).

---

## 4. Normalization vs. Intentional Denormalization

### Normalize to 3NF / BCNF by default
- One authoritative place per fact; zero update anomalies.
- Separate volatile columns (e.g., `last_seen_at`, `login_count`) into a narrow satellite table to prevent full-row MVCC bloat and HOT-update destruction on wide parent tables.

### Denormalize ONLY with documented invariants
Valid reasons to denormalize:
1. **Historical snapshots (mandatory in billing/ERP):** Copy `customer_legal_name`, `billing_address`, `unit_price_minor`, and `tax_rate_bps` onto `invoices` / `invoice_line_items` at issuance. Changing the customer's address tomorrow must **never** alter last year's invoice.
2. **Read-heavy rollups:** Maintain `account_balances` incrementally inside the same transaction as ledger postings, or use materialized views (`REFRESH MATERIALIZED VIEW CONCURRENTLY`) with an explicit staleness SLA.
3. **JSONB metadata / extension fields:** Only for truly tenant-customizable, non-relational attributes. Do not dump relational foreign keys or searchable core columns into JSONB.

---

## 5. Advanced Constraints (PostgreSQL 16/17)

### `NULLS NOT DISTINCT` (PG 15+)
Prevents duplicate "default" rows when a nullable column participates in a unique constraint:
```sql
CREATE UNIQUE INDEX uq_tax_rules__tenant_region_category
  ON billing.tax_rules (tenant_id, country_code, state_code)
  NULLS NOT DISTINCT;
```

### Exclusion Constraints (Zero Double-Booking)
Requires `btree_gist` when mixing equality (`=`) with range overlap (`&&`):
```sql
CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TABLE scheduling.bookings (
  id          UUID        NOT NULL PRIMARY KEY,
  tenant_id   UUID        NOT NULL,
  resource_id UUID        NOT NULL,
  during      TSTZRANGE   NOT NULL,
  status      TEXT        NOT NULL DEFAULT 'confirmed',
  CONSTRAINT ck_bookings__non_empty CHECK (NOT isempty(during) AND lower_inc(during) AND NOT upper_inc(during)),
  CONSTRAINT ex_bookings__no_overlap EXCLUDE USING gist (
    tenant_id WITH =,
    resource_id WITH =,
    during WITH &&
  ) WHERE (status IN ('held', 'confirmed'))
);
```

### Column Ordering & Padding (PostgreSQL)
PostgreSQL aligns fixed-width columns to CPU word boundaries (`8`, `4`, `2`, `1` byte). On tables with hundreds of millions of rows, ordering columns largest-to-smallest eliminates wasted padding bytes per row (can save 8–24 bytes/row):
1. `UUID` (16B), `BIGINT`, `TIMESTAMPTZ`, `DOUBLE PRECISION` (8B)
2. `INTEGER`, `DATE`, `REAL` (4B)
3. `SMALLINT` (2B)
4. `BOOLEAN`, `CHAR(1)` (1B)
5. Variable-length (`TEXT`, `NUMERIC`, `JSONB`, `BYTEA`) at the end.

---

## 6. Partitioning Criteria

Partition only when **at least one** of the following holds:
- Table size exceeds **100M rows** or **50–100 GB** (and indexes no longer fit comfortably in RAM).
- Fast bulk **retention drops** are needed (`DROP TABLE audit_events_y2024m01` is instant metadata lock vs hours of `DELETE` + vacuum bloat).
- Queries consistently filter on the partition key (e.g., `created_at` range or `tenant_id` hash).

> **Warning:** Every `UNIQUE` / `PRIMARY KEY` constraint on a partitioned table in PostgreSQL and MySQL **must include the partition key**. Over-partitioning (> 1,000 active partitions in PG) degrades planning time and memory usage; use monthly partitions for moderate volume, daily only for extreme ingestion (> 10M rows/day).

```sql
CREATE TABLE audit.events (
  id          BIGINT      GENERATED ALWAYS AS IDENTITY,
  tenant_id   UUID        NOT NULL,
  actor_id    UUID,
  action      TEXT        NOT NULL,
  payload     JSONB       NOT NULL DEFAULT '{}'::jsonb,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT pk_audit_events PRIMARY KEY (id, created_at)
) PARTITION BY RANGE (created_at);

CREATE TABLE audit.events_y2026m01 PARTITION OF audit.events
  FOR VALUES FROM ('2026-01-01 00:00:00+00') TO ('2026-02-01 00:00:00+00');
CREATE TABLE audit.events_default PARTITION OF audit.events DEFAULT;
```
Manage future partitions automatically with `pg_partman` or a scheduled idempotent job with alerting if the `DEFAULT` partition ever receives rows.

---

## 7. Anti-Patterns Checklist

- EAV (Entity-Attribute-Value) tables for core queryable domain objects — use typed tables or `JSONB` with GIN indexes instead.
- Comma-separated IDs inside a `TEXT` column — breaks FKs, indexing, and updates.
- Polymorphic FK pairs (`entity_type`, `entity_id`) without integrity — prefer separate nullable FK columns with a `CHECK (num_nonnulls(invoice_id, order_id, ticket_id) = 1)` constraint, or class-table inheritance.
- Missing `NOT NULL` on columns that are logically required.
- Missing `CHECK` constraints on status strings, percentages, currencies, and non-negative quantities.
- Missing indexes on foreign key columns (PostgreSQL does **not** auto-create indexes on FK referencing columns).
