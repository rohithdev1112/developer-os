# Folder Structure Blueprint: CRM Domain (Multi-Tenant B2B)

> **Scope:** Modular monolith structure for a multi-tenant B2B CRM (Accounts, Contacts, Leads, Pipelines/Deals, Activities, Assignments, Permissions, Import/Export, Audit, Integrations).

---

## 1. Canonical Module Layout

```text
crm-platform/src/
├── bootstrap/
├── config/
├── shared/
│   ├── kernel/                               # TenantId, Money, EmailAddress, PhoneNumber, DateRange
│   ├── authz/                                # RBAC + Record-Ownership / Territory / Team scope evaluator
│   └── outbox/                               # Transactional Outbox relay + idempotent consumer table
└── modules/
    ├── identity/                             # Tenants, Users, Teams, Roles, Sessions, SSO, API Keys
    ├── accounts/                             # Organizations/Companies, hierarchy, domain dedupe, custom fields
    ├── contacts/                             # People, opt-in/GDPR consent, suppression, merge history
    ├── leads/                                # Inbound capture, scoring, qualification, atomic convert -> Account+Contact+Deal
    ├── pipelines/                            # Configurable stages, Deals/Opportunities, probability, weighted forecast
    ├── activities/                           # Calls, emails, meetings, notes, tasks, timeline projection
    ├── automations/                          # Safe declarative trigger/condition/action rules (NO eval!)
    ├── imports-exports/                      # Streaming CSV/XLSX async jobs, formula-injection sanitization
    ├── search/                               # Tenant-scoped global search index projection
    ├── reporting/                            # Read-only CQRS projections (pipeline velocity, conversion funnel)
    ├── integrations/                         # Email/calendar sync (OAuth), webhooks, ACL adapters
    └── audit/                                # Immutable append-only compliance audit log
```

Inside each core module (e.g., `modules/pipelines/`):
```text
modules/pipelines/
├── index.ts                                  # Public facade & event contracts (DealWonV1, DealStageChangedV1)
├── domain/
│   ├── deal.aggregate.ts                     # Stage transition rules, amount Money VO, close reason invariants
│   ├── pipeline.entity.ts                    # Ordered stage definitions, win/loss stage rules
│   ├── stage-transition.policy.ts            # Required-field gates before moving stage
│   └── events/
├── application/
│   ├── commands/                             # CreateDeal, MoveDealStage, WinDeal, LoseDeal, ReassignDealOwner
│   ├── queries/                              # GetDealTimeline, ListPipelineBoard (cursor per stage), GetForecast
│   └── ports/
├── infrastructure/
│   ├── persistence/                          # Composite (tenant_id, id) repos + RLS
│   └── projections/                          # Denormalized board/forecast read models
└── presentation/
    └── http/                                 # Versioned /api/v1/deals, /api/v1/pipelines
```

---

## 2. CRM-Specific Architectural & Security Invariants

| Concern | Mandatory Rule |
|---|---|
| **Record-Level Visibility** | Enforce **tenant + scope** (`own`, `team`, `territory`, `all`) in every read/write query and search index query — never trust UI filter params. |
| **Lead Conversion Atomicity** | Converting a Lead to Account + Contact + Deal executes inside **one atomic DB transaction** with idempotency key so retries never create duplicate customers. |
| **Custom Fields** | Store validated typed JSONB (with server-side schema metadata per tenant, bounded count/size, allowlisted keys, GIN index) — never dynamically `ALTER TABLE` per tenant. |
| **Contact Deduplication & Merge** | Soft-link merged record IDs (`merged_into_id`) and preserve timeline/audit history; never silently hard-delete merged records. |
| **CSV Export Formula Injection** | Prefix exported cell values starting with `=`, `+`, `-`, `@`, `\t`, `\r` with `'` to prevent spreadsheet formula execution. |
| **GDPR / Consent Suppression** | Track explicit email/SMS consent state and support DSAR export + anonymization without breaking financial/audit referential integrity. |
| **Automation Engine Security** | Use strictly declarative AST/JSON rules — **never** `eval()`, `new Function()`, or dynamic script execution of tenant expressions. |

---

## 3. Verification Checklist

- [ ] Cross-tenant AND cross-team record visibility tests pass across list, detail, search, and CSV export endpoints.
- [ ] Lead conversion is atomic and idempotent under concurrent double-clicks.
- [ ] Deal monetary amounts use integer minor units + ISO 4217 currency (with FX snapshot date on close).
- [ ] CSV import runs asynchronously with row-level error report, tenant concurrency cap, and file-size/type validation.
- [ ] Every ownership transfer, export, merge, and stage change writes an immutable audit event.
