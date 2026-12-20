# SaaS Platform Domain Stack Standard

> **Base Contract:** Inherits [base-contract.md](../../.ai/standards/base-contract.md) and [README.md](../../.ai/standards/README.md).  
> **Canonical Domain Specs:** [saas-multi-tenant.md](../../.ai/domains/saas-multi-tenant.md) · [multi-tenant-isolation.md](../../.ai/security/multi-tenant-isolation.md) · [multi-tenancy-rls.md](../../.ai/database/multi-tenancy-rls.md) · [billing.md](./billing.md)  
> **Scope:** End-to-end multi-tenant B2B/B2C SaaS platform foundation — global identities vs. workspaces, RBAC/custom roles, enterprise SSO & SCIM, tenant lifecycle, centralized plan entitlements & atomic quotas, custom domains, noisy-neighbor controls, and GDPR-safe offboarding.

---

## 1. Folder Structure

```text
saas-platform/src/
├── bootstrap/                  # Composition root, tenant context wiring, worker bootstrapping
├── config/                     # Schema-validated env, reserved slugs, region & TLS configs
├── shared/
│   ├── kernel/                 # TenantId, UserId, MembershipId, PermissionsVersion
│   ├── tenant-context/         # AsyncLocalStorage / request-scoped tenant & RLS setter
│   ├── outbox/                 # Transactional outbox relay + idempotent consumers
│   └── audit/                  # Dual-actor immutable audit log writer (actor + impersonator)
└── modules/
    ├── identity/               # Global human users, sessions, passwordless/MFA, invitations
    ├── tenants/                # Workspaces, reserved-slug guard, lifecycle state machine
    ├── memberships/            # User-to-tenant join, system/custom roles, last-owner invariant
    ├── entitlements/           # Centralized plan feature flags, addon overrides, atomic quotas
    ├── sso-scim/               # OIDC/SAML verified-domain SSO & SCIM 2.0 provisioning
    ├── domains/                # Custom hostname DNS TXT proof, ACME TLS, cookie isolation
    ├── onboarding/             # Idempotent org provisioning, seed defaults, setup checklists
    ├── feature-flags/          # Progressive rollout flags decoupled from paid entitlements
    └── offboarding/            # Cooling window, legal archive export, purge & crypto-shredding
```

- Every module `MUST` keep vertical-slice boundaries (`domain/`, `application/`, `infrastructure/`, `presentation/`, public `index.ts`) per [folder-structure.md](../../.ai/standards/folder-structure.md).
- Decouple billing ledger mechanics into [billing.md](./billing.md) and internal back-office operations into [admin-crm.md](./admin-crm.md).

---

## 2. Naming Convention

| Artifact | Convention | Example Pattern |
|---|---|---|
| Tenant statuses | Explicit lifecycle `snake_case` enum | `provisioning`, `active`, `past_due`, `suspended`, `pending_deletion`, `deleted` |
| Isolation tiers | Explicit tenancy mode | `pool`, `silo` |
| Entitlement keys | `<module>_<capability>` `snake_case` | `sso_saml`, `custom_domains`, `seats`, `api_requests_monthly` |
| Cache & storage keys | Mandatory tenant prefix | `t:<tenant_id>:...` |
| System roles | Lowercase canonical identifiers | `owner`, `admin`, `member`, `viewer`, `billing_admin` |
| Domain events | `saas.entity.past-tense.vN` | `saas.tenant.provisioned.v1`, `saas.membership.deprovisioned.v1` |
| REST API routes | Versioned tenant-scoped or explicit workspace paths | `/api/v1/tenants/{id}/memberships`, `/api/v1/entitlements` |

- Defer shared casing rules to [naming.md](../../.ai/standards/naming.md) and [database/naming.md](../../.ai/database/naming.md).

---

## 3. Architecture

- **Global identity decoupled from tenants:** Model human `users` globally and associate them with `tenants` through `tenant_memberships` carrying role, status, and `permissions_version` so a single person can participate in multiple workspaces with distinct roles.
- **Complete idempotent tenant lifecycle:** Enforce the explicit state machine `provisioning -> active -> past_due -> suspended -> pending_deletion -> deleted`. Onboarding provisioning (user + tenant + owner membership + default roles/settings + trial subscription) `MUST` run idempotently in one atomic flow keyed by `Idempotency-Key`.
- **Last-owner invariant:** Reject demoting, suspending, or removing the final active `owner` of any tenant (`409 Conflict` requiring ownership transfer first).
- **Centralized entitlements & atomic quotas:** Never scatter plan-name conditionals across business code. Route all feature checks and quota limits through one Entitlement Service returning structured upgrade metadata (`403` RFC 9457 error). Enforce seat/resource quotas via atomic conditional SQL updates (`used < limit_value`) inside transactions so concurrent invites cannot exceed caps.
- **Downgrade & over-quota grace:** Never silently delete customer data on downgrade or failed payment. Place `past_due` tenants into soft read-only mode (preserving billing updates and exports) during dunning grace windows, and block only *new* creation above downgraded limits.
- **Verified-domain SSO & immediate SCIM revocation:** Require DNS TXT domain ownership proof before enforcing OIDC/SAML SSO to prevent account pre-hijacking. SCIM deprovisioning (`active: false`) `MUST` immediately suspend membership, bump `permissions_version`, and revoke active sessions and WebSocket connections.
- **GDPR-safe offboarding:** Require `owner` role, step-up MFA, and typed confirmation to enter a cooling-off window (`pending_deletion`, e.g., 14–30 days). Final purge archives statutory billing records, deletes/anonymizes all tenant data across DB/Redis/object storage/search/queues (or crypto-shreds per-tenant DEKs), revokes keys/webhooks, and logs an immutable completion record.
- **Reference docs:** [feature-driven-architecture.md](../../.ai/standards/feature-driven-architecture.md), [api-standards.md](../../.ai/standards/api-standards.md), and [error-standards.md](../../.ai/standards/error-standards.md).

---

## 4. Security Rules

- **Defense-in-depth tenant isolation:** Enforce tenant boundaries at every layer: authenticated server-side context resolution (never trusting client-supplied `tenantId` alone), PostgreSQL Row-Level Security (RLS), composite `(tenant_id, id)` FKs, tenant-prefixed Redis keys, scoped object-storage paths, and tenant-tagged queue jobs per [multi-tenant-isolation.md](../../.ai/security/multi-tenant-isolation.md) and [multi-tenancy-rls.md](../../.ai/database/multi-tenancy-rls.md).
- **Reserved-slug protection:** Block high-value/infrastructure slugs (`www`, `api`, `app`, `admin`, `auth`, `mail`, `status`, `docs`, `cdn`, `billing`, `support`, `webhook`, `static`, `assets`, `root`) at validation AND database layers to prevent subdomain takeover and phishing.
- **Custom-domain cookie isolation:** Require DNS TXT proof before routing traffic for custom hostnames, automate TLS issuance, and scope session cookies strictly to each hostname — never share session cookies across tenant custom domains and the primary app origin per [sessions.md](../../.ai/security/sessions.md).
- **Strict SSO assertion validation:** Validate OIDC/SAML issuer, audience, `InResponseTo`, cryptographic signature, and expiration strictly; keep SSO secrets encrypted with KMS envelope encryption per [authentication.md](../../.ai/security/authentication.md) and [jwt.md](../../.ai/security/jwt.md).
- **Rapid permission invalidation:** Keep access JWT TTL short (`<= 15 min`), validate `permissions_version` on sensitive ops/cache reads, and push revocation signals to live WebSockets on role change or removal per [authorization-rbac-abac.md](../../.ai/security/authorization-rbac-abac.md).
- **Noisy-neighbor isolation:** Enforce tenant-scoped rate limits, per-query `statement_timeout`, queue fair-scheduling, and an optional `silo` isolation escape hatch for regulated enterprise accounts per [rate-limiting.md](../../.ai/security/rate-limiting.md).
- **Break-glass impersonation:** Keep impersonation disabled by default except via audited support workflows requiring ticket ID, `<= 30 min` TTL, un-dismissible banner, dual-actor (`actor_id` + `impersonated_by`) logs, and hard blocks on password/MFA/API-key/billing/deletion actions. See [admin-crm.md](./admin-crm.md) for full operator governance.
- **Security baseline:** Satisfy [owasp-top10.md](../../.ai/security/owasp-top10.md), [owasp-api-top10.md](../../.ai/security/owasp-api-top10.md), and [owasp-asvs.md](../../.ai/security/owasp-asvs.md).

---

## 5. Performance Rules

- **Tenant-leading composite indexes:** Prefix high-cardinality indexes with `tenant_id` so RLS-scoped queries stay fast and avoid cross-tenant sequential scans per [indexing.md](../../.ai/database/indexing.md).
- **Low-latency entitlement reads:** Cache immutable or version-tagged entitlement snapshots in Redis with `t:<tenant_id>:` keys and instant invalidation on plan/addon changes; fall back to Primary DB on write-path quota checks per [redis.md](../../.ai/database/redis.md).
- **Pool & timeout safety:** Apply transaction-scoped connection pooling (`SET LOCAL` tenant context cleared cleanly per tx) with bounded `statement_timeout` and `idle_in_transaction_session_timeout` per [connection-pooling.md](../../.ai/database/connection-pooling.md).
- **Fair-scheduled background queues:** Partition or throttle async jobs per tenant so a single large import/sync cannot starve smaller workspaces.
- **Regional data residency:** Route tenant DB/storage connections according to `data_region` metadata without leaking cross-region replicas.

---

## 6. Testing Rules

- **Automated tenant isolation suite (CI blocker):** Run tests proving Tenant A cannot read, mutate, search, export, receive webhooks for, or access cached/stored objects belonging to Tenant B across every endpoint and worker.
- **Concurrent quota race tests:** Send parallel seat invitations and resource creations at `limit - 1`; assert exactly one succeeds and the cap is never breached.
- **Lifecycle & offboarding tests:** Verify idempotent provisioning under double-submit, last-owner removal rejection (`409`), `past_due` read-only grace mode, cooling-window cancellation, and complete purge verification across DB, Redis, search, and object storage.
- **SSO / SCIM security tests:** Test invalid SAML/OIDC signatures, mismatched audience/issuer, unverified-domain pre-hijacking denial, and immediate session/WebSocket kill on SCIM deactivation.
- **Reserved-slug & custom-domain tests:** Verify reserved slugs fail validation/DB checks and session cookies never bleed across hostnames.
- **Noisy-neighbor tests:** Verify per-tenant rate limits and queue fairness isolate traffic spikes to the offending tenant.
- **General standard:** Inherit pyramid and coverage gates from [testing-standards.md](../../.ai/standards/testing-standards.md).

---

## 7. Code Review Checklist

- [ ] Every DB table, query, cache key, storage path, and queue payload is strictly scoped by `tenant_id`.
- [ ] `tenantId` is derived from authenticated session/context, never blindly trusted from request body/query.
- [ ] Plan/feature gating goes through the centralized Entitlement Service (zero scattered plan-name checks).
- [ ] Seat and usage quotas enforce limits atomically inside DB transactions.
- [ ] Reserved-slug blocklist is enforced at both API validation and DB constraints.
- [ ] Last active `owner` cannot be demoted, suspended, or removed without transferring ownership.
- [ ] Role changes and SCIM deactivation bump `permissions_version` and revoke live sessions immediately.
- [ ] Custom domains require DNS TXT proof and isolate cookies strictly per hostname.
- [ ] Tenant deletion requires step-up MFA + cooling window and purges all downstream stores cleanly.
- [ ] Impersonation sessions carry dual-actor claims, time limits, visual banner, and blocked sensitive mutations.

---

## 8. Common Mistakes

| Mistake | Security / Reliability Risk | Required Remediation |
|---|---|---|
| Scattering `plan === 'pro'` conditionals everywhere | Entitlement drift and missed upgrade gates | Centralize behind one Entitlement Service |
| Checking seat count in JS before inserting invite | Concurrent invites exceed paid plan limits | Atomic conditional `UPDATE ... WHERE used < limit_value` |
| Allowing user-supplied `tenantId` without membership check | Critical cross-tenant data breach (BOLA) | Resolve tenant from auth context + RLS + membership check |
| Leaving tenant slugs open to `admin` / `billing` / `api` | Subdomain phishing and route hijacking | Enforce reserved-slug blocklist at API and DB layers |
| Allowing SSO auto-link on unverified email domains | Enterprise account pre-hijacking | Require DNS TXT domain ownership proof first |
| Using long-lived JWTs without revocation versioning | Terminated employees retain workspace access | Short JWT TTL (`<= 15m`) + `permissions_version` + revoke push |
| Incomplete offboarding leaving Redis/S3/search data | GDPR right-to-erasure compliance failure | Maintain tested store manifest + automated purge verifier |
| Sharing session cookies across parent & custom domains | Cross-tenant session fixation/bleed | Strictly isolate cookies per hostname |

---

## 9. AI Instructions

- **Read first:** Load [saas-multi-tenant.md](../../.ai/domains/saas-multi-tenant.md), [multi-tenant-isolation.md](../../.ai/security/multi-tenant-isolation.md), and [multi-tenancy-rls.md](../../.ai/database/multi-tenancy-rls.md) before modifying SaaS identity, tenancy, or entitlement modules.
- **Never weaken isolation:** Never bypass RLS, drop `tenant_id` from composite keys/cache prefixes, trust client-provided tenant/role IDs, or disable `permissions_version` checks for convenience.
- **Decompose cross-cutting work:** Keep billing ledger changes aligned with [billing.md](./billing.md) and operator/support consoles aligned with [admin-crm.md](./admin-crm.md).
- **Clarify enterprise policies:** Do NOT invent cooling-window lengths, regional residency laws, silo pricing tiers, or customer opt-in requirements for support impersonation — confirm explicitly.
- **Verify empirically:** Execute cross-tenant isolation, concurrent quota, lifecycle, and revocation tests on every relevant change.

---

## 10. Production Checklist

- [ ] CI tenant isolation suite covers all HTTP endpoints, GraphQL/RPC resolvers, search queries, storage paths, and workers.
- [ ] PostgreSQL RLS policies enabled and verified using non-superuser app runtime role (`FORCE ROW LEVEL SECURITY` where applicable).
- [ ] Reserved-slug list seeded, synced across DNS/router, and protected by DB constraint.
- [ ] Atomic quota counters initialized and concurrency-tested for seats, API calls, and storage.
- [ ] OIDC/SAML SSO assertion verification, DNS TXT domain verification, and SCIM immediate deprovisioning tested.
- [ ] Custom-domain TLS automation and per-hostname cookie isolation verified.
- [ ] GDPR offboarding purge manifest tested end-to-end (DB, Redis, S3, search, queues, webhooks, API keys).
- [ ] Noisy-neighbor rate limits, DB timeouts, and queue fair-scheduling alerts active.
- [ ] Completed [owasp-asvs.md](../../checklists/owasp-asvs.md), [database-migration.md](../../checklists/database-migration.md), [disaster-recovery.md](../../checklists/disaster-recovery.md), and [production-launch.md](../../checklists/production-launch.md).
