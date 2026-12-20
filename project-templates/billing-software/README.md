# Billing Software Starter Pack — Project Template

> **Reusable Zero-Source-Code Template:** Copy this pack into a new financial-grade billing, invoicing, subscription, and double-entry ledger repository to establish strict accounting invariants, PCI scope minimization, checklists, and AI coding guardrails before writing application code.  
> **Authority Chain:** [AGENTS.md](../../AGENTS.md) · [Standards Index](../../.ai/standards/README.md) · [Billing Stack Standard](../../stack-standards/domains/billing.md) · [Billing Domain Spec](../../.ai/domains/billing.md)

---

## 1. Overview

This starter pack defines the production blueprint for **financial-grade billing software** covering:

- **Catalog & Versioned Pricing:** Products, immutable versioned prices, tiered/usage pricing, coupons, and authoritative server-side checkout calculation.
- **Subscriptions, Metering & Dunning:** Full subscription lifecycle (`trialing`, `active`, `past_due`, `paused`, `canceled`), exact proration previews, idempotent metered usage rollups, and smart dunning retry/grace schedules.
- **Invoicing, Snapshots & Tax/E-Invoicing:** Draft -> issued immutable **snapshots**, **gapless fiscal sequential numbering**, credit notes, jurisdiction-aware tax adapters (VAT/GST/reverse charge/sales tax), and statutory WORM archival (UBL/Peppol/PDF).
- **Double-Entry General Ledger:** Chart of accounts, immutable `journal_entries` & `journal_lines`, deferred DB balance constraint trigger (`SUM(debits) === SUM(credits)`), deferred revenue recognition, and daily trial-balance verification.
- **Payments & Webhooks (PCI SAQ-A):** Client-side tokenized payment methods only (zero PAN/CVV on backend servers), raw-body **HMAC webhook verification**, replay-window guard, deduplicating inbox table, and daily gateway payout reconciliation.

---

## 2. Non-Negotiable Domain Invariants

| Invariant | Enforcement Requirement |
|---|---|
| **Zero IEEE-754 Floats** | Store all money in `BIGINT` minor units (ISO-4217 exponent map) and tax/FX/unit rates in `NUMERIC(20, 6)` or basis points (`_bps`). Allocate rounding remainders via largest-remainder math. |
| **Double-Entry Balance Law** | `SUM(debits) === SUM(credits)` per currency and >= 2 lines per journal entry, enforced in the domain layer **and** by a deferred PostgreSQL constraint trigger. |
| **Strict Immutability** | Issued invoices, credit notes, payment allocations, and posted journal entries are never updated or deleted (`UPDATE`/`DELETE` revoked from runtime DB role). Reverse via credit notes or reversing journals. |
| **Gapless Fiscal Numbering** | Allocate invoice/credit-note numbers inside the committing transaction via row-locked counter table (`invoice_sequences`), never auto-increment sequences that leave gaps on rollback. |
| **Issuance-Time Snapshots** | Moving `Draft -> Issued` copies immutable seller/buyer legal names, addresses, tax IDs, line descriptions, unit prices, and tax regimes onto the invoice so profile edits never rewrite historical PDFs. |
| **PCI SAQ-A & HMAC Webhooks** | Never touch, log, or store raw PAN/CVV. Verify raw-body HMAC webhook signatures (constant-time + `<= 5 min` replay window) and deduplicate `(provider, provider_event_id)` in a unique inbox table. |
| **Server-Side Checkout & Dunning** | Accept identifiers (`priceId`, `quantity`, `couponCode`) only; compute totals server-side. Handle declined payments with smart dunning retries + read-only grace period (never abrupt deletion). |

---

## 3. Recommended Technology Stack

| Layer | Baseline Standard | Reference |
|---|---|---|
| **Web Frontend** | Next.js (App Router), React, TypeScript strict, Tailwind CSS, tokenized payment elements only | [nextjs.md](../../stack-standards/frontend/nextjs.md), [billing-invoice-ux.md](../../.ai/ui-ux/billing-invoice-ux.md) |
| **Backend API** | Node.js >= 22 LTS + Express (or PHP 8.3+ Laravel) Clean Architecture with gateway ACL ports | [nodejs.md](../../stack-standards/backend/nodejs.md), [payments.md](../../.ai/backend/payments.md), [webhooks.md](../../.ai/backend/webhooks.md) |
| **Primary Database** | PostgreSQL 16/17 with RLS, `BIGINT` minor units, deferred balance trigger, WORM-safe grants | [postgresql.md](../../stack-standards/database/postgresql.md), [double-entry-ledger.md](../../.ai/database/double-entry-ledger.md) |
| **Cache & Queues** | Redis 7+ (rate limits, short-lived cache; entitlement/balance writes always read Primary DB) | [redis.md](../../.ai/database/redis.md) |
| **Archival Storage** | Private WORM/Object-Lock storage for statutory PDF & e-invoice XML (7–10 yr retention) | [billing-pci-tax.md](../../checklists/billing-pci-tax.md) |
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

Copy [./.env.example](./.env.example) to `.env` for local development only using **sandbox/test gateway keys**. **Never commit real `.env` files, live payment gateway secrets, webhook signing secrets, tax API keys, or KMS keys.** Store production secrets in a secret manager with documented key-rotation procedures per [env-config-standards.md](../../.ai/standards/env-config-standards.md) and [payment-pci.md](../../.ai/security/payment-pci.md).

---

## 6. Pack Contents & Cross-References

| Artifact | Purpose |
|---|---|
| [./blueprint.md](./blueprint.md) | Folder tree, architecture, ledger invariants, state machines, failure modes, naming, Git/branch strategy, init workflow, AI context template |
| [./checklists.md](./checklists.md) | Operational dependency, security, performance, testing, deployment, docs, and DoD checklists |
| [./template.manifest.json](./template.manifest.json) | Machine-readable pack manifest (stack, env keys, standards/module refs, CI/Docker refs, skill tags) |
| [./.env.example](./.env.example) | Placeholder-only environment variable template tailored to payments, tax, ledger, and dunning |

### Related Governance, Security, Testing & Deployment Docs

- **Architecture & Folder Layout:** [folder-structures/billing.md](../../.ai/standards/folder-structures/billing.md) · [double-entry-ledger.md](../../.ai/database/double-entry-ledger.md) · [idempotency.md](../../.ai/backend/idempotency.md)
- **Security & Compliance:** [payment-pci.md](../../.ai/security/payment-pci.md) · [webhook-security.md](../../.ai/security/webhook-security.md) · [owasp-top10.md](../../.ai/security/owasp-top10.md) · [billing-pci-tax.md](../../checklists/billing-pci-tax.md)
- **Testing & Verification:** [testing-standards.md](../../.ai/standards/testing-standards.md) · [owasp-asvs.md](../../checklists/owasp-asvs.md)
- **Deployment & Recovery:** [deployment-standards.md](../../.ai/standards/deployment-standards.md) · [database-migration.md](../../checklists/database-migration.md) · [disaster-recovery.md](../../checklists/disaster-recovery.md) · [production-launch.md](../../checklists/production-launch.md)
- **External AI Skills Registry:** [registry.json](../../.ai/skills/registry.json) · [routing-matrix.md](../../.ai/skills/routing-matrix.md)
