# SaaS Starter Pack — Operational Checklists

> **Companion:** [./blueprint.md](./blueprint.md) · [SaaS Stack Standard](../../stack-standards/domains/saas.md) · [OWASP ASVS Checklist](../../checklists/owasp-asvs.md)

---

## 1. Dependency Checklist

- [ ] Runtime versions pinned (Node.js >= 22 LTS + pnpm >= 9, PostgreSQL 16/17, Redis 7+); lockfile frozen in CI.
- [ ] Standards-compliant OIDC/SAML verification library selected (strict signature, issuer, audience, `InResponseTo`, expiry checks).
- [ ] Password hashing uses Argon2id (or bcrypt cost >= 12) for non-SSO accounts; WebAuthn/TOTP library vetted.
- [ ] Schema validator (Zod) active at HTTP, SCIM, webhook, and environment config boundaries.
- [ ] Dependency audit (`pnpm audit` / Dependabot / Renovate) active with zero unresolved critical/high CVEs.
- [ ] External AI skills bound via [registry.json](../../.ai/skills/registry.json) — zero copied skill repos.

---

## 2. Security Checklist

- [ ] `tenant_id` derived exclusively from authenticated session/context — never trusted from request body/query/header without membership verification.
- [ ] PostgreSQL RLS enabled with `FORCE ROW LEVEL SECURITY` using a non-superuser app runtime role.
- [ ] Every table, query, cache key (`t:<tenant_id>:...`), queue payload, search filter, and storage prefix strictly tenant-scoped.
- [ ] Reserved-slug blocklist (`www`, `api`, `app`, `admin`, `auth`, `mail`, `status`, `docs`, `cdn`, `billing`, `support`, `webhook`, `static`, `assets`, `root`) enforced at API and DB layers.
- [ ] OIDC/SAML SSO requires DNS TXT domain ownership proof before enforcing domain auto-link; secrets stored via KMS envelope encryption.
- [ ] SCIM 2.0 bearer tokens are tenant-scoped, hashed at rest, and revocable; `active: false` immediately suspends membership, bumps `permissions_version`, and revokes sessions/WebSockets.
- [ ] Custom domains require DNS TXT verification, automated TLS issuance, and **strict per-hostname cookie isolation**.
- [ ] Access JWT TTL kept short (`<= 15 min`); `permissions_version` checked on sensitive ops and cache reads.
- [ ] Last active `owner` cannot be demoted, suspended, or removed without ownership transfer (`409 Conflict`).
- [ ] Offboarding requires `owner` role + step-up MFA + typed workspace confirmation + cooling window before final purge/crypto-shredding.
- [ ] Support impersonation disabled by default (when enabled, governed by dual-actor audit, ticket ID, `<= 30m` TTL, banner, and blocked sensitive actions per [admin-crm.md](../../stack-standards/domains/admin-crm.md)).
- [ ] Zero secrets in Git (`gitleaks` clean); [owasp-asvs.md](../../checklists/owasp-asvs.md) and [owasp-api-top10.md](../../.ai/security/owasp-api-top10.md) verified.

---

## 3. Performance Checklist

- [ ] High-cardinality indexes lead with `tenant_id` so RLS-scoped queries avoid cross-tenant sequential scans.
- [ ] Entitlement snapshots cached in Redis (`t:<tenant_id>:...`) with instant invalidation on plan/addon change; write-path quota checks hit Primary DB.
- [ ] Transaction-scoped connection pooling clears `SET LOCAL` context cleanly per transaction with bounded `statement_timeout` and `idle_in_transaction_session_timeout`.
- [ ] Noisy-neighbor rate limits (per-tenant + per-route) enforced at API/edge layer.
- [ ] Background queues apply per-tenant fair scheduling so large imports/syncs cannot starve smaller tenants.
- [ ] Regional `data_region` routing verified to avoid unintended cross-region DB reads/latency.
- [ ] Critical tenant-scoped queries verified with `EXPLAIN ANALYZE`.

---

## 4. Testing Checklist

- [ ] **CI-blocking tenant isolation suite:** Proves Tenant A cannot read, mutate, search, export, receive webhooks for, or access cached/stored objects belonging to Tenant B across every route and worker.
- [ ] Concurrent quota race tests fire parallel invites/creations at `limit - 1`; assert exactly one succeeds and limit is never breached.
- [ ] Idempotent onboarding test double-submits tenant creation with the same `Idempotency-Key`; asserts single workspace created.
- [ ] Lifecycle tests cover last-owner removal (`409`), `past_due` soft read-only grace mode, cooling-window cancel, and full offboarding purge verification across DB, Redis, S3, search, and queues.
- [ ] SSO/SCIM tests verify invalid signatures, wrong issuer/audience, unverified-domain pre-hijack denial, and immediate session/WS kill on SCIM deactivation.
- [ ] Reserved-slug tests confirm API and DB reject blocked slugs; custom-domain tests confirm zero cross-hostname cookie bleed.
- [ ] Noisy-neighbor tests verify rate limits and queue fairness isolate spikes to the offending tenant.

---

## 5. Deployment Checklist

- [ ] Expand-contract reversible migrations (including `FORCE RLS` policies and reserved-slug constraints) verified on staging per [database-migration.md](../../checklists/database-migration.md).
- [ ] Reserved-slug list synced across DNS/edge router, API config, and database seed constraint.
- [ ] Custom-domain TLS automation (ACME/Cloudflare for SaaS) tested with DNS TXT verification and renewal alerting.
- [ ] KMS keys, JWT rotation keys, and regional DB/storage routing configured via secret manager/IaC.
- [ ] Noisy-neighbor rate limits, DB timeouts, pool saturation, and queue fair-scheduling alerts active.
- [ ] Hardened non-root containers, health/readiness probes, and security headers verified per [docker/security-hardening.md](../../docker/security-hardening.md).
- [ ] GDPR offboarding purge manifest dry-run tested in staging; PITR backup/restore drill passed per [disaster-recovery.md](../../checklists/disaster-recovery.md).

---

## 6. Documentation Checklist

- [ ] `README.md` accurately covers stack, quickstart, env setup, and links to `billing-software` and `admin-crm` boundaries.
- [ ] OpenAPI 3.1 contract documents tenant-scoped routes, RFC 9457 `PLAN_UPGRADE_REQUIRED` errors, SCIM 2.0 endpoints, and `Idempotency-Key` headers.
- [ ] ADRs recorded for `pool` vs. `silo` criteria, cooling-window length, data residency regions, crypto-shredding vs. hard-delete, and impersonation policy.
- [ ] Runbooks published for GDPR offboarding/purge verification, SSO certificate rotation, custom-domain TLS failure, and noisy-neighbor throttling.
- [ ] `.env.example` lists every env variable using placeholder values only.
- [ ] `.ai/memory/project-standards.md` maintained with repo-specific rules and verification commands.

---

## 7. Definition of Done Checklist

- [ ] All acceptance criteria and SaaS invariants (decoupled identity, RLS, centralized entitlements, atomic quotas, SSO/SCIM, custom-domain isolation, noisy-neighbor safety) satisfied.
- [ ] Lint, format, typecheck, unit, **tenant isolation suite**, integration, security scan, and production build all pass cleanly in CI.
- [ ] PR reviewed and approved (2 approvals including `CODEOWNERS` for `shared/tenant-context/`, `sso-scim/`, `offboarding/`, and `migrations/`).
- [ ] [owasp-asvs.md](../../checklists/owasp-asvs.md) and [production-launch.md](../../checklists/production-launch.md) signed off for launch-critical changes.
- [ ] Diff is minimal and clean — zero stray logs, secrets, dead code, or unrelated lockfile churn.
- [ ] Docs, OpenAPI contract, ADRs, and runbooks updated in the same PR.
