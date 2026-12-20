# CRM Starter Pack — Project Template

> **Reusable Zero-Source-Code Template:** Copy this pack into a new customer-facing multi-tenant B2B/B2C revenue CRM repository to establish architecture, data-hygiene controls, operational checklists, and AI coding guardrails before writing application code.  
> **Authority Chain:** [AGENTS.md](../../AGENTS.md) · [Standards Index](../../.ai/standards/README.md) · [CRM Stack Standard](../../stack-standards/domains/crm.md) · [CRM Domain Spec](../../.ai/domains/crm.md)  
> **Boundary Note:** For internal staff-only super-admin/ops tooling, use [../admin-crm/README.md](../admin-crm/README.md) — never mix internal operator tooling into customer-facing CRM apps.

---

## 1. Overview

This starter pack defines the production blueprint for a **multi-tenant revenue CRM** covering:

- **Leads & Intake:** Lead capture, scoring, deduplication, qualification, and **atomic lead conversion**.
- **Accounts & Contacts:** B2B parent/child company hierarchies, multi-contact roles, normalized identity deduplication, lossless merge redirects, and GDPR/CCPA/DPDP consent & suppression state.
- **Pipelines & Deals:** Multiple configurable pipelines, ordered stages, exit criteria, append-only `deal_stage_history`, multi-currency close-time FX snapshots, and versioned quotes/CPQ basics.
- **Activities & Omnichannel Sync:** Calls, emails, meetings, notes, tasks, cursor-paginated activity timelines, and KMS-encrypted Gmail/Outlook/calendar OAuth sync.
- **Automations, Search & Forecasting:** Declarative AST/JSON workflow rules (zero dynamic eval), tenant- and visibility-filtered command-palette search, async CSV imports/exports, and weighted pipeline forecasting.

---

## 2. Non-Negotiable Domain Invariants

| Invariant | Enforcement Requirement |
|---|---|
| **Tenant + Record-Level Visibility** | Enforce both `tenant_id` AND record scope (`own`, `team`, `territory`, `all`) inside SQL queries, search indexes, timelines, and async exports — never only in client filters. |
| **Atomic Lead Conversion** | Lock the lead row (`FOR UPDATE`) in a single DB transaction, verify `status !== 'converted'`, match/create Account + Contact + optional Deal, migrate activities, write outbox event, and require `Idempotency-Key`. |
| **Lossless Entity Merge** | Re-parent all deals, activities, quotes, and invoices in one transaction, record an immutable `entity_merges` redirect link, and preserve the **most restrictive** `do_not_contact` / unsubscribe flag. |
| **Append-Only Stage History** | Require structured `lost_reason_code` when moving to `lost`; append every stage change to `deal_stage_history` (never overwrite history). |
| **Frozen Close-Time FX Snapshots** | Store `amount_minor` (`BIGINT`) + `currency`, plus snapshotted `fx_rate_to_base` and `base_amount_minor` at close time so won deals never shift with live FX rates. |
| **Bounded Typed Custom Fields** | Validate JSONB `custom_fields` against tenant metadata schemas (max keys, strict types, bounded lengths) — never alter tables dynamically per tenant. |
| **OAuth Sync & GDPR Suppression** | Encrypt Gmail/Outlook refresh tokens via KMS envelope encryption, isolate private emails, track consent source/timestamp, enforce suppression lists, and support GDPR export/anonymization. |

---

## 3. Recommended Technology Stack

| Layer | Baseline Standard | Reference |
|---|---|---|
| **Web Frontend** | Next.js (App Router), React, TypeScript strict, Tailwind CSS, virtualized tables + keyboard-accessible Kanban | [nextjs.md](../../stack-standards/frontend/nextjs.md), [crm-erp-dashboard-ux.md](../../.ai/ui-ux/crm-erp-dashboard-ux.md) |
| **Backend API** | Node.js >= 22 LTS + Express (or PHP 8.3+ Laravel) modular monolith with vertical slices | [nodejs.md](../../stack-standards/backend/nodejs.md), [express.md](../../stack-standards/backend/express.md) |
| **Primary Database** | PostgreSQL 16/17 with RLS, composite `(tenant_id, id)` keys, `pg_trgm` / FTS | [postgresql.md](../../stack-standards/database/postgresql.md), [multi-tenancy-rls.md](../../.ai/database/multi-tenancy-rls.md) |
| **Search & Cache** | Redis 7+ (tenant-prefixed forecast caches, rate limits) + optional Meilisearch/OpenSearch | [redis.md](../../.ai/database/redis.md) |
| **Async Pipelines** | Worker queues for CSV import/export, email/calendar OAuth sync, deduplication scans | [webhooks.md](../../.ai/backend/webhooks.md) |
| **Containers & CI** | Hardened non-root Docker images, GitHub Actions CI & security scanning | [docker/README.md](../../docker/README.md), [workflows/README.md](../../.github/workflows/README.md) |

---

## 4. Quickstart Commands

```text
1. Copy starter pack docs into docs/project-template/ (and README.md + .env.example to repo root).
2. Create local env file from .env.example and replace every CHANGE_ME / YOUR_* placeholder.
3. Install dependencies:            pnpm install
4. Start local PostgreSQL & Redis:  docker compose -f docker-compose.postgres.yml -f docker-compose.redis.yml up -d
5. Apply DB migrations & seeds:     pnpm db:migrate && pnpm db:seed
6. Run quality gates:               pnpm lint && pnpm typecheck && pnpm test && pnpm build
7. Sync AI instruction adapters:    scripts/sync-ai-config.ps1 (or .sh) from developer-os
```

---

## 5. Environment Configuration Note

Copy [./.env.example](./.env.example) to `.env` for local development only. **Never commit real `.env` files, Gmail/Outlook OAuth client secrets, KMS keys, SMTP/DKIM credentials, or search API keys.** Store staging and production secrets exclusively in a secret manager per [env-config-standards.md](../../.ai/standards/env-config-standards.md) and [secrets.md](../../.ai/security/secrets.md).

---

## 6. Pack Contents & Cross-References

| Artifact | Purpose |
|---|---|
| [./blueprint.md](./blueprint.md) | Folder tree, architecture, state machines, failure modes, naming, Git/branch strategy, init workflow, AI context template |
| [./checklists.md](./checklists.md) | Operational dependency, security, performance, testing, deployment, docs, and DoD checklists |
| [./template.manifest.json](./template.manifest.json) | Machine-readable pack manifest (stack, env keys, standards/module refs, CI/Docker refs, skill tags) |
| [./.env.example](./.env.example) | Placeholder-only environment variable template tailored to revenue CRM integrations |

### Related Governance, Security, Testing & Deployment Docs

- **Architecture & Folder Layout:** [folder-structures/crm.md](../../.ai/standards/folder-structures/crm.md) · [folder-structure.md](../../.ai/standards/folder-structure.md) · [soft-delete.md](../../.ai/database/soft-delete.md)
- **Security & Compliance:** [owasp-top10.md](../../.ai/security/owasp-top10.md) · [multi-tenant-isolation.md](../../.ai/security/multi-tenant-isolation.md) · [authorization-rbac-abac.md](../../.ai/security/authorization-rbac-abac.md) · [data-retention-gdpr.md](../../.ai/database/data-retention-gdpr.md) · [crm-erp-compliance.md](../../checklists/crm-erp-compliance.md)
- **UI/UX & Accessibility:** [data-tables-grids.md](../../.ai/ui-ux/data-tables-grids.md) · [ux-states.md](../../.ai/ui-ux/ux-states.md) · [accessibility-wcag.md](../../.ai/ui-ux/accessibility-wcag.md)
- **Testing & Deployment:** [testing-standards.md](../../.ai/standards/testing-standards.md) · [deployment-standards.md](../../.ai/standards/deployment-standards.md) · [database-migration.md](../../checklists/database-migration.md) · [production-launch.md](../../checklists/production-launch.md)
- **External AI Skills Registry:** [registry.json](../../.ai/skills/registry.json) · [routing-matrix.md](../../.ai/skills/routing-matrix.md)
