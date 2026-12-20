# Domain Blueprint: Multi-Tenant CRM Platform

> **Core Modules:** Leads, Contacts, Accounts (Companies), Deals/Pipelines, Activities/Timeline, Tasks, Notes, Reporting, Audit Log  
> **Tenancy:** Strict shared-database multi-tenancy with `tenant_id` + PostgreSQL RLS (`FORCE ROW LEVEL SECURITY`)  
> **Currency:** Integer minor units (`BIGINT`) + explicit ISO-4217 currency code

---

## 1. Core Data Model & Relationships

```text
tenants 1──* users (memberships + RBAC roles)
tenants 1──* accounts (companies)
accounts 1──* contacts
accounts 1──* deals ──* pipeline_stages
leads ──(atomic convert tx)──▶ account + contact + optional deal
(account | contact | deal | lead) 1──* activities (call, email, meeting, note, task)
tenants 1──* audit_logs (append-only)
```

### Mandatory Database Invariants
- Composite foreign keys `(tenant_id, account_id)` prevent cross-tenant linking of contacts/deals/activities.
- Unique active email per tenant on `contacts` (`UNIQUE (tenant_id, lower(email)) WHERE deleted_at IS NULL`).
- Lead conversion executes in **one atomic DB transaction** with an idempotency key so retries never create duplicate accounts/deals.
- Deal stage transitions validated against allowed pipeline rules and logged in `deal_stage_history` for velocity/conversion analytics.

---

## 2. Authorization & Field-Level Visibility

| Role | Scope | Key Restrictions |
|---|---|---|
| `owner` / `admin` | All tenant records | Manage pipelines, roles, billing, CSV exports |
| `manager` | Assigned teams/territories | Reassign deals, approve discounts |
| `rep` | Owned + shared records | Cannot bulk export PII or delete closed-won deals |
| `viewer` | Read-only scoped records | Zero mutations |

- **CSV Export Security:** Guard against CSV formula injection (prefix cells starting with `=`, `+`, `-`, `@`, `\t`, `\r` with `'`), enforce export permission + rate limit, and record every export in `audit_logs`.

---

## 3. Search, Timeline & Performance

- Index `(tenant_id, owner_id, status, updated_at DESC)` for "My Deals" / Kanban queries.
- Keyset pagination on activity timelines and contact directories (never unbounded `OFFSET`).
- Full-text search (`pg_trgm` / `tsvector` scoped by `tenant_id`) with strict min-query length & debouncing.
- Custom fields stored in validated `JSONB` schema per tenant (allowlisted types + indexed hot fields only).

---

## 4. Security & Privacy Controls

- Encrypt OAuth email/calendar integration tokens at rest with envelope encryption.
- Redact contact PII (emails, phones, addresses) from application logs and error telemetry.
- Support GDPR/CCPA data-subject export & erasure without breaking historical deal revenue totals.
- Webhook integrations signed with HMAC-SHA256 + retry queue with dead-letter handling.
