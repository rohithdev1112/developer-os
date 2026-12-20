# SaaS Starter Pack — Project Template

> **Reusable Zero-Source-Code Template:** Copy this pack into a new multi-tenant B2B/B2C SaaS platform repository to establish tenant isolation, decoupled identity/memberships, entitlements/quotas, enterprise SSO/SCIM, custom domains, noisy-neighbor controls, and GDPR-safe offboarding before writing application code.  
> **Authority Chain:** [AGENTS.md](../../AGENTS.md) · [Standards Index](../../.ai/standards/README.md) · [SaaS Stack Standard](../../stack-standards/domains/saas.md) · [SaaS Multi-Tenant Spec](../../.ai/domains/saas-multi-tenant.md)  
> **Companions:** For billing ledger mechanics see [../billing-software/README.md](../billing-software/README.md). For internal operator tooling see [../admin-crm/README.md](../admin-crm/README.md).

---

## 1. Overview

This starter pack defines the production blueprint for a **multi-tenant B2B/B2C SaaS platform foundation** covering:

- **Decoupled Identity & Tenancy:** Global human `users`, isolated `tenants`/workspaces, and `tenant_memberships` with roles, status, and `permissions_version` (one human can belong to multiple organizations with distinct roles).
- **Complete Tenant Lifecycle:** Idempotent provisioning (`provisioning -> active -> past_due -> suspended -> pending_deletion -> deleted`), last-owner protection, read-only `past_due` grace mode, and GDPR-safe cooling-window offboarding + purge/crypto-shredding.
- **Centralized Entitlements & Atomic Quotas:** Single Entitlement Service for plan feature flags and addon overrides, plus atomic conditional SQL quota updates so concurrent invites/writes never breach caps.
- **Enterprise Readiness:** Verified-domain **OIDC/SAML SSO**, **SCIM 2.0** immediate deprovisioning, **custom domains** (DNS TXT proof + ACME TLS + per-hostname cookie isolation), and regional data residency routing.
- **Defense-in-Depth & Noisy-Neighbor Controls:** **PostgreSQL RLS**, composite keys, tenant-prefixed caches/queues/storage, reserved-slug protection, per-tenant rate limits, DB timeouts, fair-scheduled queues, and optional `silo` escape hatch.

---

## 2. Non-Negotiable Domain Invariants

| Invariant | Enforcement Requirement |
|---|---|
| **Decoupled User / Tenant / Membership** | Keep `users` global and bind to `tenants` via `tenant_memberships` carrying role, status, and `permissions_version`. Never hardcode a single `tenant_id` column on `users`. |
| **PostgreSQL RLS & Defense-in-Depth** | Resolve `tenant_id` strictly from authenticated context (never trust client-supplied `tenantId`); enforce RLS (`FORCE ROW LEVEL SECURITY`), composite `(tenant_id, id)` FKs, `t:<tenant_id>:` Redis keys, and scoped storage/queues. |
| **Centralized Entitlements & Atomic Quotas** | Zero scattered `plan === 'pro'` checks; route all feature/limit gates through the Entitlement Service and enforce quotas with atomic SQL `UPDATE ... WHERE used < limit_value`. |
| **Last-Owner & Lifecycle Safety** | Reject demoting/removing the last active `owner` (`409 Conflict`). Keep `past_due` tenants read-only during dunning grace (never delete data on failed renewal). |
| **Verified-Domain SSO & Instant SCIM Kill** | Require DNS TXT proof before enforcing OIDC/SAML SSO. SCIM `active: false` immediately suspends membership, bumps `permissions_version`, and revokes live sessions & WebSockets. |
| **Custom-Domain Cookie Isolation & Slugs** | Require DNS TXT proof before routing custom hostnames; isolate session cookies per hostname. Block reserved slugs (`www`, `api`, `app`, `admin`, `billing`, etc.) at API and DB layers. |
| **Noisy-Neighbor Controls** | Enforce per-tenant rate limits, DB `statement_timeout` & `idle_in_transaction_session_timeout`, fair-scheduled async queues, and an optional `silo` tier for regulated accounts. |

---

## 3. Recommended Technology Stack

| Layer | Baseline Standard | Reference |
|---|---|---|
| **Web Frontend** | Next.js (App Router), React, TypeScript strict, Tailwind CSS, workspace switcher & onboarding UX | [nextjs.md](../../stack-standards/frontend/nextjs.md), [react.md](../../stack-standards/frontend/react.md) |
| **Backend API** | Node.js >= 22 LTS + Express modular monolith with request-scoped `AsyncLocalStorage` tenant context | [nodejs.md](../../stack-standards/backend/nodejs.md), [express.md](../../stack-standards/backend/express.md) |
| **Primary Database** | PostgreSQL 16/17 with non-superuser RLS runtime role & transaction-scoped pooling | [postgresql.md](../../stack-standards/database/postgresql.md), [multi-tenancy-rls.md](../../.ai/database/multi-tenancy-rls.md) |
| **Cache & Queues** | Redis 7+ (`t:<tenant_id>:` prefixed entitlement cache, rate limiters, revocation pub/sub, fair queues) | [redis.md](../../.ai/database/redis.md) |
| **Auth, SSO & TLS** | Short-TTL JWT (`<= 15m`), WebAuthn/MFA, OIDC/SAML assertions, SCIM 2.0, ACME/SaaS custom TLS | [authentication.md](../../.ai/security/authentication.md), [sessions.md](../../.ai/security/sessions.md) |
| **Containers & CI** | Hardened non-root Docker images, automated CI tenant-isolation suite, security scanning | [docker/README.md](../../docker/README.md), [workflows/README.md](../../.github/workflows/README.md) |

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

Copy [./.env.example](./.env.example) to `.env` for local development only. **Never commit real `.env` files, JWT signing keys, KMS keys, SSO client secrets, SCIM bearer tokens, or TLS/DNS provider tokens.** Manage production secrets exclusively via a secret manager per [env-config-standards.md](../../.ai/standards/env-config-standards.md) and [secrets.md](../../.ai/security/secrets.md).

---

## 6. Pack Contents & Cross-References

| Artifact | Purpose |
|---|---|
| [./blueprint.md](./blueprint.md) | Folder tree, architecture, tenant lifecycle, SSO/SCIM/domain flows, failure modes, naming, Git/branch strategy, init workflow, AI context template |
| [./checklists.md](./checklists.md) | Operational dependency, security, performance, testing, deployment, docs, and DoD checklists |
| [./template.manifest.json](./template.manifest.json) | Machine-readable pack manifest (stack, env keys, standards/module refs, CI/Docker refs, skill tags) |
| [./.env.example](./.env.example) | Placeholder-only environment variable template tailored to multi-tenant SaaS controls |

### Related Governance, Security, Testing & Deployment Docs

- **Architecture & Isolation:** [multi-tenancy-rls.md](../../.ai/database/multi-tenancy-rls.md) · [multi-tenant-isolation.md](../../.ai/security/multi-tenant-isolation.md) · [folder-structure.md](../../.ai/standards/folder-structure.md)
- **Auth & Security:** [authentication.md](../../.ai/security/authentication.md) · [authorization-rbac-abac.md](../../.ai/security/authorization-rbac-abac.md) · [jwt.md](../../.ai/security/jwt.md) · [sessions.md](../../.ai/security/sessions.md) · [owasp-top10.md](../../.ai/security/owasp-top10.md)
- **Testing & Deployment:** [testing-standards.md](../../.ai/standards/testing-standards.md) · [deployment-standards.md](../../.ai/standards/deployment-standards.md) · [database-migration.md](../../checklists/database-migration.md) · [disaster-recovery.md](../../checklists/disaster-recovery.md) · [production-launch.md](../../checklists/production-launch.md)
- **External AI Skills Registry:** [registry.json](../../.ai/skills/registry.json) · [routing-matrix.md](../../.ai/skills/routing-matrix.md)
