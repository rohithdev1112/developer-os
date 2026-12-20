# CRM Domain Stack Standard

> **Base Contract:** Inherits [base-contract.md](../../.ai/standards/base-contract.md) and [README.md](../../.ai/standards/README.md).  
> **Canonical Domain Specs:** [crm.md](../../.ai/domains/crm.md) · [folder-structures/crm.md](../../.ai/standards/folder-structures/crm.md) · [crm-erp-dashboard-ux.md](../../.ai/ui-ux/crm-erp-dashboard-ux.md) · [crm-erp-compliance.md](../../checklists/crm-erp-compliance.md)  
> **Scope:** Customer-facing multi-tenant B2B/B2C revenue CRM covering leads, accounts, contacts, configurable pipelines/deals, activities, quotes, forecasting, omnichannel sync, and tenant-level permissions. For internal back-office platform operations, use [admin-crm.md](./admin-crm.md).

---

## 1. Folder Structure

```text
crm-platform/src/
├── bootstrap/                  # Composition root, workers, DI bindings
├── config/                     # Schema-validated env, OAuth, mail, and rate-limit configs
├── shared/
│   ├── kernel/                 # TenantId, Money, NormalizedEmail, PhoneE164, DateRange
│   ├── authz/                  # RBAC + record visibility evaluator (own, team, territory, all)
│   ├── outbox/                 # Transactional outbox relay + idempotent event consumers
│   └── audit/                  # Append-only compliance and merge audit writer
└── modules/
    ├── identity/               # Tenants, users, teams, territories, roles, SSO, sessions
    ├── accounts/               # Company hierarchies, normalized domain dedupe, custom fields
    ├── contacts/               # People, opt-in/consent state, suppression, merge redirects
    ├── leads/                  # Intake, scoring, qualification, atomic conversion workflow
    ├── pipelines/              # Pipelines, ordered stages, deals, stage history, exit criteria
    ├── quotes/                 # Versioned CPQ proposals, approvals, e-sign handoff
    ├── activities/             # Calls, emails, meetings, notes, tasks, timeline feed
    ├── automations/            # Declarative AST/JSON workflow rules (strictly no dynamic eval)
    ├── search/                 # Tenant- and scope-filtered global command-palette search
    ├── reporting/              # Read-only weighted pipeline, velocity, and win/loss models
    ├── imports-exports/        # Async CSV import/export pipelines with sanitization
    └── integrations/           # Gmail/Outlook/calendar OAuth adapters, webhooks, ACLs
```

- Maintain strict vertical-slice encapsulation (`domain/`, `application/`, `infrastructure/`, `presentation/`, public `index.ts`) per [folder-structure.md](../../.ai/standards/folder-structure.md).
- Keep UI pipeline/table views isolated from domain transition policies; expose public events (`lead.converted.v1`, `deal.stage_changed.v1`, `deal.won.v1`) via module facades.

---

## 2. Naming Convention

| Artifact | Convention | Example Pattern |
|---|---|---|
| Core entities / aggregates | `PascalCase` domain nouns | `Lead`, `Account`, `Contact`, `Deal`, `PipelineStage` |
| Commands / actions | Verb + entity + intent | `ConvertLead`, `MoveDealStage`, `MergeContacts`, `CloseDealWon` |
| Visibility scopes | Lowercase enumerated tier | `own`, `team`, `territory`, `all` |
| Normalized identity keys | Explicit `_normalized` / `_e164` suffix | `email_normalized`, `domain_normalized`, `phone_e164` |
| Monetary fields | Minor units + explicit ISO-4217 currency | `amount_minor`, `currency`, `base_amount_minor`, `fx_rate_to_base` |
| Domain events | `crm.entity.past-tense.vN` | `crm.lead.converted.v1`, `crm.deal.won.v1` |
| REST API routes | Versioned plural resources + state actions | `/api/v1/leads/{id}/convert`, `/api/v1/deals/{id}/move-stage` |

- Defer shared naming and SQL conventions to [naming.md](../../.ai/standards/naming.md) and [database/naming.md](../../.ai/database/naming.md).

---

## 3. Architecture

- **Composite tenant-scoped schema:** Every core table `MUST` use composite `(tenant_id, id)` primary/foreign keys, `TIMESTAMPTZ` timestamps, optimistic concurrency `version` columns, and explicit soft-delete `deleted_at` (excluding GDPR hard erasure) per [multi-tenancy-rls.md](../../.ai/database/multi-tenancy-rls.md) and [soft-delete.md](../../.ai/database/soft-delete.md).
- **Atomic lead conversion:** Lead conversion `MUST` execute in a single DB transaction locking the lead row, verifying it is not already converted, matching or creating Account/Contact/Deal, migrating activities, writing the outbox event, and storing conversion links.
- **Append-only stage history & exit criteria:** Moving a deal to `lost` `MUST` require a structured `lost_reason_code`. Moving to `won` locks amount/currency/FX snapshot. Every transition appends to `deal_stage_history` to preserve accurate stage-velocity analytics.
- **Multi-currency close snapshots:** Store native `amount_minor` + `currency` alongside snapshotted `fx_rate_to_base` and `base_amount_minor` at close time so historical revenue never shifts with live FX movements.
- **Deduplication & lossless merge:** Normalize emails, domains, and E.164 phone numbers. Account/contact merges `MUST` re-parent all deals, activities, quotes, and invoices in one transaction, record an immutable `entity_merges` redirect link, and preserve the most restrictive `do_not_contact`/unsubscribe flag.
- **Bounded typed custom fields:** Store tenant custom fields in validated JSONB governed by tenant metadata schemas (max key count, strict value types, bounded lengths) — never execute dynamic `ALTER TABLE` per tenant.
- **Declarative automation engine:** Evaluate workflow triggers/conditions via allow-listed JSON/AST schemas inside bounded workers — never via dynamic code evaluation.
- **Reference docs:** [feature-driven-architecture.md](../../.ai/standards/feature-driven-architecture.md), [error-standards.md](../../.ai/standards/error-standards.md), and [api-standards.md](../../.ai/standards/api-standards.md).

---

## 4. Security Rules

- **Tenant + record-level visibility:** Enforce both `tenant_id` AND record scope (`own`, `team`, `territory`, `all`) inside SQL predicates, search-index queries, timeline feeds, and async export jobs — never rely on client-side filters per [authorization-rbac-abac.md](../../.ai/security/authorization-rbac-abac.md) and [multi-tenant-isolation.md](../../.ai/security/multi-tenant-isolation.md).
- **Optimistic locking on edits:** Require `If-Match` / `version` checks on contact, account, and deal updates to prevent silent overwrites across concurrent reps.
- **OAuth token protection:** Encrypt Gmail/Outlook/calendar refresh tokens using envelope encryption (KMS + AES-256-GCM), request minimal OAuth scopes, and isolate private emails from shared team timelines per [secrets.md](../../.ai/security/secrets.md).
- **CSV import/export hardening:** Validate imports asynchronously with bounded file size/row caps and strict schemas. Neutralize formula injection on export by prefixing cells beginning with `=`, `+`, `-`, `@`, tab, or carriage return with a literal single quote.
- **GDPR / CCPA / DPDP hygiene:** Track consent status, opt-in source, and timestamps; enforce suppression lists on outreach; support right-to-access export and anonymization erasure that retains anonymized financial aggregates per [data-retention-gdpr.md](../../.ai/database/data-retention-gdpr.md).
- **Bulk email abuse controls:** Require verified sending domains (SPF/DKIM/DMARC), enforce per-tenant daily send quotas, and check suppression lists at dispatch time per [rate-limiting.md](../../.ai/security/rate-limiting.md).
- **Rich-text sanitization:** Sanitize all email bodies, notes, and activity descriptions against stored XSS before storage and rendering per [xss.md](../../.ai/security/xss.md).
- **Audit trail:** Log ownership transfers, stage moves, record merges, exports, and permission changes immutably per [auditing.md](../../.ai/database/auditing.md).

---

## 5. Performance Rules

- **Targeted composite indexes:** Index `(tenant_id, owner_id, stage_id, expected_close_date)` for boards/dashboards and partial unique `(tenant_id, email_normalized)` for active deduplication and inbound email threading per [indexing.md](../../.ai/database/indexing.md).
- **Global search architecture:** Serve command-palette lookup from trigram GIN indexes or a dedicated tenant-scoped search index (Meilisearch/OpenSearch) with debounced queries and strict ACL filtering.
- **Per-stage cursor pagination:** Load Kanban pipeline columns and activity timelines with cursor pagination; aggregate column totals server-side rather than downloading all deals to the browser.
- **Virtualized UI tables:** Render high-row-count account/contact/deal grids with virtualization, server-side multi-sort, and saved filter views per [data-tables-grids.md](../../.ai/ui-ux/data-tables-grids.md).
- **Short-TTL forecast caching:** Run pipeline forecast and win/loss reports against read replicas with tenant-scoped cache keys and bounded TTLs per [redis.md](../../.ai/database/redis.md) and [query-optimization.md](../../.ai/database/query-optimization.md).
- **Async bulk pipelines:** Execute CSV imports, exports, deduplication scans, and email sync polling in background workers with per-tenant fair-scheduling caps.

---

## 6. Testing Rules

- **Isolation & visibility matrix tests:** Verify cross-tenant AND cross-team (`own` vs. `team` vs. `all`) access denial across list, detail, search, activity timeline, and export endpoints.
- **Atomic conversion tests:** Fire concurrent lead-conversion requests with identical and distinct idempotency keys; assert exactly one Account/Contact/Deal set is created.
- **Merge integrity tests:** Merge accounts/contacts carrying deals, notes, and suppression flags; assert zero orphaned foreign keys, redirect preservation, and retained opt-out status.
- **Stage transition & FX tests:** Verify missing `lost_reason_code` rejects, `deal_stage_history` stays append-only, and won-deal base amounts remain immutable after FX rate updates.
- **CSV security tests:** Verify formula-injection payloads are neutralized on export and malformed/oversized imports fail cleanly with row-level error reports.
- **Automation safety tests:** Verify malformed or recursive workflow rules terminate safely within execution budgets without code execution.
- **UI accessibility & state tests:** Test keyboard-accessible stage movement alternative to drag-and-drop and verify loading/empty/error/success states per [accessibility-wcag.md](../../.ai/ui-ux/accessibility-wcag.md) and [testing-standards.md](../../.ai/standards/testing-standards.md).

---

## 7. Code Review Checklist

- [ ] Every query, search index call, and export job enforces `tenant_id` plus record visibility scope.
- [ ] Lead conversion executes atomically inside one DB transaction with `Idempotency-Key` support.
- [ ] Contact/account merges re-parent all child records, preserve history, and keep strictest consent/suppression state.
- [ ] Deal amounts use `BIGINT` minor units + currency + frozen close-time FX snapshot (no floats).
- [ ] Stage changes append to `deal_stage_history` and validate required exit criteria server-side.
- [ ] Custom fields validate strictly against tenant metadata schema with key/size limits.
- [ ] OAuth email/calendar tokens are encrypted at rest with minimal scopes and private visibility respected.
- [ ] CSV exports neutralize spreadsheet formulas; imports run asynchronously with error reports.
- [ ] Workflow automations use strictly declarative AST/JSON evaluation (zero dynamic `eval`/script execution).
- [ ] Concurrent edits honor `If-Match` / `version` optimistic locking with graceful `409`/`412` UI rollback.

---

## 8. Common Mistakes

| Mistake | Risk / Failure Mode | Required Remediation |
|---|---|---|
| Checking team visibility only in frontend filters | Horizontal data leak across sales reps | Enforce scope predicates in SQL, search, and exports |
| Non-atomic lead conversion without idempotency | Double-clicks create duplicate accounts/deals | Single DB tx with row lock + `Idempotency-Key` |
| Allowing arbitrary unvalidated JSONB custom fields | Storage bloat, slow queries, schema chaos | Enforce tenant field schema, max keys, and strict types |
| Hard-deleting merged contacts | Broken activity history and lost opt-out state | Soft-link via `entity_merges` and retain strictest suppression |
| Overwriting deal stage column without history | Impossible velocity/conversion analytics | Append every move to immutable `deal_stage_history` |
| Unsanitized CSV exports | Spreadsheet formula-injection compromise | Neutralize leading formula characters before streaming |
| Drag-and-drop-only Kanban boards | WCAG accessibility failure for keyboard users | Provide keyboard/menu stage-move control |
| Evaluating tenant automation strings dynamically | Remote code execution (RCE) vulnerability | Restrict automations to declarative JSON/AST engine |

---

## 9. AI Instructions

- **Read first:** Load [crm.md](../../.ai/domains/crm.md), [folder-structures/crm.md](../../.ai/standards/folder-structures/crm.md), and [multi-tenant-isolation.md](../../.ai/security/multi-tenant-isolation.md) before modifying CRM modules.
- **Distinguish from internal ops:** Do NOT place super-admin impersonation, platform-wide IP allow-listing, or cross-tenant operator tooling here — route those to [admin-crm.md](./admin-crm.md).
- **Preserve invariants:** Never remove record visibility predicates, optimistic version checks, `deal_stage_history` appends, consent checks, or CSV neutralization when refactoring.
- **Validate edge cases:** Account explicitly for duplicate emails, soft-deleted records, timezone differences on `due_at`/`expected_close_date`, and multi-currency rounding.
- **Verify empirically:** Always add/run tests proving tenant isolation, team scope enforcement, atomic conversion, and merge integrity.

---

## 10. Production Checklist

- [ ] Cross-tenant and cross-team record-level isolation suite passing in CI.
- [ ] Partial unique indexes on normalized email/domain active and verified for soft-deleted re-creation flows.
- [ ] Global search index synced, lag-monitored, and filtering strictly by tenant and record visibility.
- [ ] OAuth email/calendar integration tokens encrypted via KMS with token revocation flow tested.
- [ ] SPF/DKIM/DMARC verification, suppression lists, and per-tenant sending quotas enforced.
- [ ] Async CSV import/export queues operational with size limits, error reports, and formula neutralization verified.
- [ ] GDPR access export and anonymization erasure workflows verified end-to-end.
- [ ] All four UI states and keyboard Kanban alternatives verified across desktop and tablet viewports.
- [ ] Backup/restore drills and structured audit logging active per [logging-standards.md](../../.ai/standards/logging-standards.md) and [production-launch.md](../../checklists/production-launch.md).
