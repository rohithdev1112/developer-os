# ERP Starter Pack — Project Template

> **Reusable Zero-Source-Code Template:** Copy this pack into a new multi-tenant Enterprise Resource Planning repository to establish architecture, compliance controls, operational checklists, and AI coding guardrails before writing application code.  
> **Authority Chain:** [AGENTS.md](../../AGENTS.md) · [Standards Index](../../.ai/standards/README.md) · [ERP Stack Standard](../../stack-standards/domains/erp.md) · [ERP Domain Spec](../../.ai/domains/erp.md)

---

## 1. Overview

This starter pack defines the production blueprint for an enterprise-grade **multi-tenant ERP platform** covering:

- **Master Data:** SKUs/items, base & alternate Units of Measure (UoM), warehouses/zones/bins, vendors, customers, tax codes, and lot/serial policies.
- **Procure-to-Pay (P2P):** Purchase Requisition -> multi-step Approval -> Purchase Order (PO) -> Goods Receipt Note (GRN) -> **3-way match** -> Vendor Bill -> AP Payment.
- **Order-to-Cash (O2C):** Sales Order -> Stock Reservation -> Pick/Pack/Ship (Delivery Note) -> AR Invoice -> Receipt.
- **Inventory & Costing:** Immutable append-only `stock_ledger_entries`, materialized `inventory_balances` updated atomically in the same transaction, FIFO/WAC cost layers, FEFO lot/serial tracking, and cycle-count variance workflows.
- **Manufacturing & Accounting Integration:** Bill of Materials (BOM) with cycle detection, work orders, yield/scrap accounting, **fiscal period locks**, and automated GL posting links.

---

## 2. Non-Negotiable Domain Invariants

| Invariant | Enforcement Requirement |
|---|---|
| **Append-Only Stock Ledger** | Never mutate `quantity_on_hand` without appending an immutable `stock_ledger_entries` row in the same DB transaction; reconcile `SUM(ledger) === balance` daily. Runtime DB role has `UPDATE`/`DELETE` revoked. |
| **Physical vs. Available Stock** | Track `on_hand_qty`, `reserved_qty`, and `quarantine_qty` separately (`available_qty = on_hand_qty - reserved_qty - quarantine_qty`). |
| **Compensating Documents Only** | Posted POs, GRNs, shipments, transfers, and journal entries are never edited or deleted; reverse via Credit Memo, Return to Vendor, or Adjustment Voucher. |
| **3-Way Match AP Control** | Block vendor bill auto-approval when PO, GRN, and Vendor Bill exceed configured price/qty tolerances; route variances to exception queues. |
| **Fiscal Period Lock** | Reject back-dated inventory or GL postings targeting closed accounting periods (`period_status = 'closed'`). |
| **Segregation of Duties (SoD)** | Server-side policy blocks the same actor from creating and approving a PO above threshold, or receiving goods and approving vendor payout. |
| **Deterministic SKU Lock Order** | Sort `(item_id, location_id, lot_id)` lexicographically before row locking (`FOR UPDATE`) to prevent AB/BA deadlocks on multi-line orders. |
| **Fixed-Precision Math & UoM** | Quantities in `NUMERIC(18, 6)` and unit costs in `NUMERIC(20, 6)` or `BIGINT` minor units (zero IEEE-754 floats); normalize mixed UoM inputs to base UoM before math. |

---

## 3. Recommended Technology Stack

| Layer | Baseline Standard | Reference |
|---|---|---|
| **Web Frontend** | Next.js (App Router), React, TypeScript strict, Tailwind CSS, virtualized grids | [nextjs.md](../../stack-standards/frontend/nextjs.md), [crm-erp-dashboard-ux.md](../../.ai/ui-ux/crm-erp-dashboard-ux.md) |
| **Backend API** | Node.js >= 22 LTS + Express (or PHP 8.3+ Laravel) Clean Architecture modular monolith | [nodejs.md](../../stack-standards/backend/nodejs.md), [express.md](../../stack-standards/backend/express.md), [php.md](../../stack-standards/backend/php.md) |
| **Primary Database** | PostgreSQL 16/17 with RLS, composite `(tenant_id, id)` keys, append-only grants | [postgresql.md](../../stack-standards/database/postgresql.md), [double-entry-ledger.md](../../.ai/database/double-entry-ledger.md) |
| **Cache & Queues** | Redis 7+ (tenant-prefixed keys, idempotent async PDF/label/reconciliation workers) | [redis.md](../../.ai/database/redis.md) |
| **Validation & Contracts** | Zod schemas, OpenAPI 3.1, RFC 9457 Problem Details errors | [api-standards.md](../../.ai/standards/api-standards.md), [zod.md](../../stack-standards/frontend/zod.md) |
| **Containers & CI** | Hardened non-root Docker images, GitHub Actions CI & security scanning | [docker/README.md](../../docker/README.md), [workflows/README.md](../../.github/workflows/README.md) |

---

## 4. Quickstart Commands

Replace `<PROJECT_NAME>` with your target repository slug after copying this pack:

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

Copy [./.env.example](./.env.example) to `.env` for local development only. **Never commit real `.env` files, database credentials, KMS keys, SMTP secrets, or webhook signing keys.** Manage staging and production secrets exclusively via a secret manager (Vault, AWS Secrets Manager, GCP Secret Manager) per [env-config-standards.md](../../.ai/standards/env-config-standards.md) and [secrets.md](../../.ai/security/secrets.md).

---

## 6. Pack Contents & Cross-References

| Artifact | Purpose |
|---|---|
| [./blueprint.md](./blueprint.md) | Folder tree, architecture, state machines, failure modes, naming, Git/branch strategy, init workflow, AI context template |
| [./checklists.md](./checklists.md) | Operational dependency, security, performance, testing, deployment, docs, and DoD checklists |
| [./template.manifest.json](./template.manifest.json) | Machine-readable pack manifest (stack, env keys, standards/module refs, CI/Docker refs, skill tags) |
| [./.env.example](./.env.example) | Placeholder-only environment variable template tailored to ERP operations |

### Related Governance, Security, Testing & Deployment Docs

- **Architecture & Folder Layout:** [folder-structures/erp.md](../../.ai/standards/folder-structures/erp.md) · [folder-structure.md](../../.ai/standards/folder-structure.md) · [transactions.md](../../.ai/database/transactions.md)
- **Security & Compliance:** [owasp-top10.md](../../.ai/security/owasp-top10.md) · [owasp-api-top10.md](../../.ai/security/owasp-api-top10.md) · [multi-tenant-isolation.md](../../.ai/security/multi-tenant-isolation.md) · [authorization-rbac-abac.md](../../.ai/security/authorization-rbac-abac.md) · [crm-erp-compliance.md](../../checklists/crm-erp-compliance.md)
- **Testing & Verification:** [testing-standards.md](../../.ai/standards/testing-standards.md) · [testing/README.md](../../.ai/testing/README.md) · [owasp-asvs.md](../../checklists/owasp-asvs.md)
- **Deployment & Recovery:** [deployment-standards.md](../../.ai/standards/deployment-standards.md) · [database-migration.md](../../checklists/database-migration.md) · [disaster-recovery.md](../../checklists/disaster-recovery.md) · [production-launch.md](../../checklists/production-launch.md)
- **External AI Skills Registry:** [registry.json](../../.ai/skills/registry.json) · [routing-matrix.md](../../.ai/skills/routing-matrix.md)
