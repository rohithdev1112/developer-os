# CRM Domain Engineering Specification

> **Scope:** Enterprise B2B/B2C CRM architecture — accounts, contacts, leads, pipelines/deals, activities, tasks, quotes, omnichannel communication, reporting, and permissions.  
> **Companion Specs:** [multi-tenancy.md](../backend/multi-tenancy.md) · [billing.md](./billing.md) · [erp.md](./erp.md)

---

## 1. Bounded Contexts & Core Domain Entities

```text
Leads & Intake        → lead capture, enrichment, scoring, deduplication, qualification → convert
Accounts & Contacts   → B2B company hierarchies, multi-contact roles, consent/GDPR preferences
Pipelines & Deals     → multiple configurable pipelines, ordered stages, probabilities, line items
Activities & Comms    → calls, emails, meetings, notes, tasks, SLA reminders, timeline feed
Quotes & Proposals    → versioned quotes (CPQ basics), approvals, e-signature, convert to invoice/order
Forecasting & Reports → weighted pipeline, stage velocity, conversion funnels, win/loss analytics
```

### Core PostgreSQL Data Model (Tenant-Scoped + RLS)
Every table uses `(tenant_id, id)` composite PK, composite FKs to enforce intra-tenant integrity, `TIMESTAMPTZ`, `version INT` (optimistic locking), and `deleted_at` soft-delete (for CRM recovery + auditability, excluding hard GDPR erasure).

| Table | Key Columns & Constraints |
|---|---|
| `accounts` | `id`, `tenant_id`, `parent_account_id` (self-FK hierarchy), `name`, `domain` (normalized lowercase), `industry`, `owner_id`, `lifecycle_stage`, `custom_fields JSONB`, `version` |
| `contacts` | `id`, `tenant_id`, `account_id`, `first_name`, `last_name`, `email_normalized` (partial unique index per tenant where `deleted_at IS NULL`), `phone_e164`, `consent_marketing`, `consent_updated_at`, `do_not_contact` |
| `leads` | `id`, `tenant_id`, `source`, `status` (`new | contacted | qualified | unqualified | converted`), `score INT`, `email_normalized`, `company_name`, `owner_id`, `converted_account_id`, `converted_contact_id`, `converted_deal_id`, `converted_at` |
| `pipelines` | `id`, `tenant_id`, `name`, `currency`, `is_default` (partial unique per tenant) |
| `pipeline_stages` | `id`, `tenant_id`, `pipeline_id`, `name`, `position INT`, `default_probability SMALLINT CHECK (0..100)`, `stage_type` (`open | won | lost`), `required_fields JSONB` |
| `deals` | `id`, `tenant_id`, `account_id`, `primary_contact_id`, `pipeline_id`, `stage_id`, `owner_id`, `title`, `amount_minor BIGINT CHECK (>= 0)`, `currency CHAR(3)`, `expected_close_date DATE`, `closed_at`, `lost_reason_code`, `stage_entered_at`, `version` |
| `deal_stage_history` | Append-only audit table: `id`, `tenant_id`, `deal_id`, `from_stage_id`, `to_stage_id`, `changed_by`, `changed_at`, `duration_seconds` |
| `activities` | Polymorphic-safe link table or explicit nullable FKs (`account_id`, `contact_id`, `deal_id`, `lead_id`), `type` (`call | email | meeting | note | task | status_change`), `due_at`, `completed_at`, `body_sanitized`, `owner_id`, `visibility` (`team | private`) |

**Indexing rules:**
- `(tenant_id, owner_id, stage_id, expected_close_date)` for Kanban & rep dashboards.
- `(tenant_id, email_normalized)` for instant deduplication and inbound email threading.
- Trigram GIN (`pg_trgm`) or dedicated search index (Meilisearch/OpenSearch/Postgres FTS) for fast global command-palette search.
- Bounded JSONB `custom_fields`: validate against tenant-defined field metadata schema (max keys, strict types, max string length) — **never** let users dump arbitrary unvalidated blobs.

---

## 2. State Machines & Domain Invariants

```mermaid
stateDiagram-v2
  [*] --> New
  New --> Contacted : log_outreach
  Contacted --> Qualified : meet_bant_criteria
  New --> Unqualified : disqualify(reason)
  Contacted --> Unqualified : disqualify(reason)
  Qualified --> Converted : convert_atomic_tx
  Unqualified --> New : reopen
  Converted --> [*]
```

### Non-Negotiable Invariants
1. **Atomic Lead Conversion:** Converting a lead executes in **one DB transaction** locking the lead (`FOR UPDATE`): verifies `status !== 'converted'`, matches or creates `Account` + `Contact` + optional `Deal`, sets `converted_*` refs & `converted_at`, migrates activities, writes outbox event `lead.converted.v1`. Double-click cannot create duplicate deals!
2. **Deal Stage Exit Criteria & History:** Moving a deal to `lost` requires a structured `lost_reason_code`. Moving to `won` locks amount/currency and optionally emits `deal.won.v1` to trigger Quote → Invoice/Order handoff. Every stage change appends to `deal_stage_history` (powers exact stage-velocity metrics — never overwrite history!).
3. **Deduplication & Merge Integrity:** Normalize emails/domains/E.164 phones. Contact/Account **merge** must re-parent all `deals`, `activities`, `quotes`, and `invoices` atomically inside one transaction, record an immutable `entity_merges` audit link (old ID redirects cleanly), and keep the most restrictive `do_not_contact` / unsubscribe flag!
4. **Currency & Multi-Currency Forecasting:** Store native `amount_minor` + `currency` AND snapshot `fx_rate_to_base` + `base_amount_minor` at close time (won deals never fluctuate retroactively when FX moves).
5. **Territory & Record-Level Visibility:** Beyond RBAC (`deal:read`), support scope tiers: `own` (rep sees own records), `team` (manager sees subtree), `all` (org-wide admin). Enforce scope predicates inside SQL queries, search filters, **and** export jobs!

---

## 3. Compliance, Security & Data Hygiene

- **GDPR / CCPA / DPDP:** Explicit marketing consent timestamps + source (`opt_in_source`), one-click unsubscribe suppression, right-to-access JSON export, right-to-erasure anonymization (scrub PII while retaining anonymized won-deal financial aggregates for tax/accounting).
- **Email/Calendar Sync Security:** Store OAuth refresh tokens (Gmail/Outlook) encrypted with envelope encryption (KMS + AES-256-GCM), request minimal scopes, isolate private emails from shared team feeds per user visibility setting.
- **CSV Import Hardening:** Parse asynchronously in worker, validate rows with Zod, neutralize CSV formula injection on **export** (prefix cells starting with `=`, `+`, `-`, `@`, `\t`, `\r` with `'`), cap import size, emit downloadable error report CSV.
- **Bulk Email Abuse Prevention:** Respect suppression lists, enforce daily per-tenant sending quotas, require verified sending domains (SPF/DKIM/DMARC).

---

## 4. UX & Operational Requirements

- **Views:** Switch seamlessly between **virtualized Data Table** (inline edit, saved filter views, multi-sort, bulk actions capped cleanly) and **Kanban Pipeline Board** (keyboard-accessible stage move alternative to drag-and-drop, column totals aggregated server-side).
- **All 4 UI states** on every list/drawer/timeline: skeleton loaders, helpful empty states with primary CTA, recoverable error banners with retry, optimistic updates with automatic rollback on `412`/`409`.
- **Command Palette (`Cmd/Ctrl+K`):** Debounced tenant-scoped search across Accounts, Contacts, Deals.
- **Activity Timeline:** Cursor-paginated chronological stream; inline composer for note/call/task with auto-save draft protection.

---

## 5. REST API Boundaries

- `POST /api/v1/leads` · `POST /api/v1/leads/{id}/convert` (requires `Idempotency-Key`)
- `GET/POST /api/v1/accounts` · `POST /api/v1/accounts/merge` (requires `Idempotency-Key`)
- `GET/POST /api/v1/contacts` · `GET/PATCH /api/v1/contacts/{id}` (`If-Match`)
- `GET/POST /api/v1/deals` · `POST /api/v1/deals/{id}/move-stage` (`If-Match`)
- `GET/POST /api/v1/activities`
- `GET /api/v1/reports/pipeline-forecast` (read replica, cached short TTL)
- `POST /api/v1/imports/contacts` (`202 Accepted` async job) · `POST /api/v1/exports/deals` (`202 Accepted`)
