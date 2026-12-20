# Database Naming Conventions

> **Scope:** Canonical naming contract for PostgreSQL 16/17, MySQL 8.x, MongoDB 7+, and Redis 7+.  
> **Rule:** Consistency eliminates quoting bugs, ORM mapping drift, and schema archaeology. All identifiers are case-insensitive lowercase `snake_case` in SQL unless explicitly noted.

---

## 1. Universal Identifier Rules (SQL)

| Rule | Standard | Bad Example | Good Example |
|---|---|---|---|
| Character set | ASCII lowercase letters, digits, underscores only (`^[a-z][a-z0-9_]*$`) | `"UserAccount"`, `user-profile` | `user_account`, `user_profile` |
| Max length | <= 63 bytes (PostgreSQL `NAMEDATALEN - 1` silently truncates at 63 chars; MySQL limit is 64) | `fk_tenant_billing_invoice_line_item_tax_jurisdiction_override_id` | `fk_inv_lines_tax_jurisdiction` |
| Reserved words | Never use SQL reserved words (`user`, `order`, `group`, `table`, `value`, `status` is fine, `key`, `check`, `desc`, `limit`) | `users` is OK; `order`, `user`, `group` are NOT | `accounts`, `orders`, `user_groups` |
| Abbreviations | Spell out nouns; only use universally standard abbreviations (`id`, `url`, `uri`, `ip`, `utc`, `iso`, `sku`, `vat`, `tax`, `ttl`, `qty`, `amt` avoided—use `amount`) | `usr_addr_ln1`, `inv_amt` | `user_address_line_1`, `invoice_amount` |
| Language | American English across all schemas, enums, and comments | `colour`, `organisation_id` | `color`, `organization_id` |
| Quoting | Never require double quotes (PG) or backticks (MySQL) for identifiers | `"FirstName"` | `first_name` |

---

## 2. Schemas, Tables, and Views

### Schemas (PostgreSQL) / Databases (MySQL)
- One schema per bounded context when isolating domains: `core`, `billing`, `crm`, `audit`, `reporting`.
- Never place application tables in `public` in multi-service PostgreSQL databases; revoke `CREATE ON SCHEMA public` from `PUBLIC`.
- Staging/ETL scratch schemas: `staging` (never mixed with OLTP tables).

### Tables
- **Plural nouns** for entity collections: `tenants`, `users`, `invoices`, `invoice_line_items`, `ledger_entries`.
- **Junction (many-to-many) tables:** combine both entities in alphabetical order or domain-meaningful order with singular/plural clarity: `role_permissions`, `project_members`, `invoice_taxes`.
- **Append-only / event / audit tables:** suffix or schema-scope clearly: `audit.events`, `billing.payment_attempts`, `billing.ledger_postings`.
- **Partitioned child tables:** `<parent>_yYYYYmMM` (e.g., `audit_events_y2026m01`) or `_p00` for hash partitions.

### Views & Materialized Views
- Views: prefix `v_` (e.g., `v_active_subscriptions`, `v_open_invoices`).
- Materialized views: prefix `mv_` (e.g., `mv_daily_tenant_revenue`).

---

## 3. Columns

| Column Category | Pattern | Example | Notes |
|---|---|---|---|
| Surrogate PK | `id` | `id` | Never `user_id` as the PK on `users` |
| Foreign key | `<singular_entity>_id` | `tenant_id`, `customer_id`, `created_by_user_id` | Always match referenced table's type |
| Role-qualified FK | `<role>_<entity>_id` | `billing_address_id`, `approved_by_user_id` | Disambiguates multiple FKs to same table |
| Boolean | `is_`, `has_`, `can_`, `should_`, `allow_` | `is_active`, `has_verified_email`, `can_refund` | Never negative names (`is_not_deleted`) |
| Timestamp (instant) | `<past_participle>_at` | `created_at`, `updated_at`, `deleted_at`, `posted_at`, `expires_at` | Always UTC (`TIMESTAMPTZ` in PG) |
| Calendar date | `<noun>_date` | `invoice_date`, `due_date`, `birth_date` | Use `DATE`, never timestamp |
| Duration | `<noun>_<unit>` | `timeout_ms`, `retention_days`, `ttl_seconds` | Always embed unit in name |
| Money (minor unit) | `<noun>_minor` or `<noun>_cents` + `currency_code` | `subtotal_minor`, `tax_minor`, `total_minor` | Integer `BIGINT`; pair with ISO-4217 `CHAR(3)` |
| Money (decimal) | `<noun>_amount` + `currency_code` | `unit_price_amount`, `exchange_rate` | `NUMERIC(20, 6)` or `NUMERIC(20, 4)` |
| Ratio / percentage | `<noun>_bps` (basis points) or `<noun>_rate` | `tax_rate_bps`, `discount_ratio` | Prefer integer bps (1% = 100 bps) where exact |
| Enum / status | `status`, `state`, `<noun>_type` | `status`, `payment_method_type` | Document valid transitions |
| External provider ID | `<provider>_<entity>_id` | `stripe_payment_intent_id` | Never overload `id` |
| JSON / JSONB | descriptive noun (avoid bare `data` if possible) | `metadata`, `shipping_snapshot`, `raw_payload` | Keep schema-versioned (`schema_version`) |
| Version / concurrency | `version` or `row_version` | `version INT NOT NULL DEFAULT 1` | For optimistic locking |

---

## 4. Constraints & Indexes

Use deterministic, explicit names so migrations can drop/alter them reliably across environments without querying auto-generated names.

| Object | Pattern | Example |
|---|---|---|
| Primary key | `pk_<table>` | `pk_invoices` |
| Foreign key | `fk_<table>__<col_or_target>` | `fk_invoices__customer_id` |
| Unique constraint | `uq_<table>__<cols>` | `uq_users__tenant_id_email` |
| Check constraint | `ck_<table>__<rule>` | `ck_invoices__total_non_negative` |
| Exclusion constraint (PG) | `ex_<table>__<rule>` | `ex_bookings__no_room_overlap` |
| B-tree index | `idx_<table>__<cols>` | `idx_invoices__tenant_id_status_due_date` |
| Partial index | `idx_<table>__<cols>_where_<cond>` | `idx_invoices__tenant_id_due_date_where_open` |
| Unique partial index | `uq_<table>__<cols>_where_<cond>` | `uq_users__tenant_id_email_where_active` |
| Covering index (PG) | `idx_<table>__<cols>_inc_<inc_cols>` | `idx_orders__tenant_created_inc_total` |
| GIN / GiST / BRIN | `<type>_<table>__<cols>` | `gin_events__payload`, `brin_audit_events__created_at` |

> **Note:** Double underscore `__` separates the table name from the column/rule segment, preventing ambiguity when table or column names contain single underscores.

---

## 5. Functions, Triggers, Sequences, and Enums (SQL)

| Object | Pattern | Example |
|---|---|---|
| Trigger function | `trg_fn_<purpose>` | `trg_fn_set_updated_at`, `trg_fn_block_mutation` |
| Trigger | `trg_<table>__<timing>_<event>_<purpose>` | `trg_ledger_entries__before_upd_del_immutable` |
| Stored function | `fn_<domain>_<verb_noun>` | `fn_ledger_assert_balanced` |
| Sequence (when explicit) | `seq_<table>__<col>` | `seq_invoices__number` |
| PostgreSQL ENUM type | `<domain>_<singular_noun>` | `billing_invoice_status` |
| Role / DB user | `<env>_<service>_<privilege>` | `prod_api_rw`, `prod_analytics_ro`, `prod_migrator` |

---

## 6. MongoDB 7+ Naming Conventions

| Object | Pattern | Example |
|---|---|---|
| Database | `snake_case` | `billing_prod` |
| Collection | plural `snake_case` | `invoices`, `webhook_deliveries`, `audit_events` |
| Document fields | `camelCase` (matches JS/TS/JSON API layer) | `tenantId`, `createdAt`, `lineItems` |
| Embedded subdocument | singular noun (`object`) or plural (`array`) | `billingAddress`, `paymentAttempts` |
| Reference ID field | `<singularEntity>Id` | `customerId`, `invoiceId` |
| Schema version field | `schemaVersion` (integer) | `schemaVersion: 2` |
| Index name | explicit `idx_<fields>_<flags>` | `idx_tenantId_status_createdAt_desc` |

**Rules:**
- Never start custom field names with `$` or include `.` or null bytes.
- Never use dynamic user-supplied strings (email, SKU, UUID) as field keys; store them as array of `{ key, value }` subdocuments so they remain indexable without unbounded index explosion.

---

## 7. Redis 7+ Key Naming Conventions

Use colon-delimited namespaces with explicit env/version/tenant prefixes and **Redis Cluster hash tags `{...}`** when multi-key operations must share a slot.

```text
<env>:v<schema_version>:{t:<tenant_id>}:<domain>:<entity>:<id>[:<attribute>]
```

| Use Case | Key Pattern | Type |
|---|---|---|
| Tenant-scoped entity cache | `prod:v1:{t:0193a...}:crm:contact:9f2c...` | Hash or String (JSON) |
| Session record | `prod:v1:auth:sess:<sha256_token_id>` | Hash |
| Rate limiter (fixed/sliding) | `prod:v1:rl:{u:42}:api_write:1734672000` | String / Sorted Set |
| Distributed lock | `prod:v1:lock:{t:0193a...}:invoice_seq:2026` | String (NX PX) |
| Stream queue | `prod:v1:stream:webhooks:outbound` | Stream |
| Idempotency guard | `prod:v1:{t:0193a...}:idem:<sha256_key>` | String |

**Rules:**
- Never use unbounded spaces, newlines, or raw PII (emails, phone numbers, raw bearer tokens) inside Redis keys; hash sensitive identifiers with SHA-256 or HMAC-SHA-256.
- Include `v<schema_version>` so breaking serialization changes roll out cleanly without flushing Redis.
- Keep keys concise (< 128 bytes typical) since every key consumes RAM in Redis's dict and replicates verbatim.
