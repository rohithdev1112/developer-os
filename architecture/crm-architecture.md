# CRM Reference Architecture

Production blueprint for multi-tenant B2B CRM platforms handling leads, contacts, accounts, deal pipelines, omnichannel activity timelines, custom fields, and granular territory/owner visibility.

---

## 1. Bounded Contexts

```mermaid
flowchart TB
    subgraph Core["CRM Modular Monolith"]
        iam["IAM & Visibility (RBAC + Owner/Team/Territory ABAC)"]
        party["Party Master (Leads, Accounts, Contacts, Deduplication)"]
        pipe["Sales Pipeline (Deals, Stages, Quotes, Win/Loss)"]
        act["Activity & Timeline (Notes, Calls, Tasks, Email/Calendar Sync)"]
        auto["Workflow Automation (Triggers, SLAs, Assignment Rules)"]
        rpt["Reporting & Search (Projected Read Models / Full-Text)"]
    end

    outbox["Outbox Relay"]
    extEmail["Email / Calendar OAuth (Gmail / M365)"]
    billing["Billing / ERP (Signed Won Quote Handoff)"]

    party --> act
    pipe --> party
    pipe --> act
    pipe --> outbox
    party --> outbox
    act --> extEmail
    outbox --> auto
    outbox --> rpt
    outbox --> billing
```

---

## 2. Core Data Model Invariants

| Entity | Key Design Decisions |
|---|---|
| `accounts` | Unique tenant-scoped external/domain hints for dedup; soft-delete + merge tombstone table (`account_merges`) preserving audit links |
| `contacts` | Many-to-many `account_contacts` join with `role` and `is_primary` (real B2B buyers move across accounts) |
| `leads` | Separate from contacts until qualification/conversion; conversion runs in **one ACID transaction** creating/linking Account + Contact + Deal and marking `converted_at` |
| `deals` | Stage transitions validated against configured pipeline state machine; monetary amounts stored in `amount_minor BIGINT` + ISO-4217 `currency_code` + optional `fx_rate_snapshot` |
| `stage_history` | Append-only transition ledger (`from_stage`, `to_stage`, `actor_id`, `changed_at`, `dwell_seconds`) powering velocity/funnel analytics |
| `activities` | Unified timeline table partitioned by `(tenant_id, occurred_at)` or indexed `(tenant_id, entity_type, entity_id, occurred_at DESC)` with cursor pagination |
| `custom_fields` | Typed schema registry (`custom_field_definitions`) + validated `JSONB` column with GIN index (or sparse typed EAV for heavy relational reporting)—**never** allow dynamic `ALTER TABLE` per tenant |

---

## 3. Record-Level Authorization (RBAC + ABAC)

CRM permissions are rarely binary. Evaluate a single centralized policy engine:

| Scope Level | Rule |
|---|---|
| `none` | Explicit deny |
| `own` | `record.owner_id = principal.user_id` |
| `team` | `record.team_id IN (principal.team_ids)` (recursive subtree for managers) |
| `territory` | `record.territory_id IN (principal.territory_ids)` |
| `tenant` | All records matching `tenant_id` |

Apply scope predicates **in the SQL query / RLS policy**, never by fetching rows into memory and filtering afterwards (which breaks pagination counts and leaks existence).

---

## 4. High-Scale & Operational Patterns

- **Bulk CSV Import:** Pre-signed upload → async worker validates rows with Zod/DTO schema → produces row-level error report CSV → chunked transactional upsert (`500` rows/batch) with dedup rules and dry-run preview.
- **Email / Calendar Sync:** Store OAuth refresh tokens encrypted with KMS envelope encryption (AES-256-GCM); sync incrementally via provider delta/history tokens; respect unsubscribe/GDPR suppression flags.
- **Deduplication & Merge:** Deterministic fuzzy match index (normalized email, domain, phone E.164). Merging re-parents child activities/deals inside one DB transaction and records a `merged_into_id` redirect so old bookmarks and webhooks keep resolving.
- **Saved Views & Filtering:** Validate filter ASTs against an explicit allowlist of sortable/filterable columns and operators—zero raw SQL interpolation from filter JSON.
- **UI Performance:** Server-side cursor pagination, virtualized data grids, optimistic stage drag-and-drop with rollback on `409 Conflict`, and explicit empty/loading/error states (see [CRM/ERP Dashboard UX](../.ai/ui-ux/crm-erp-dashboard-ux.md)).

---

## 5. Security & Compliance Checklist Hooks

- Export/download endpoints require explicit permission (`crm.export`), rate limits, watermarking/metadata, and immutable audit log entries (who exported how many rows and when).
- Field-level masking/redaction for sensitive attributes (national ID, tax ID, personal phone) based on role.
- GDPR right-to-erasure scrubs PII fields across `contacts`, `leads`, `activities`, and search projections while retaining anonymized deal aggregates for revenue reporting.

See [CRM Domain Rules](../.ai/domains/crm.md) and [CRM/ERP Compliance Checklist](../checklists/crm-erp-compliance.md).
