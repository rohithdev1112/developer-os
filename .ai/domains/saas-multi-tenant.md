# Multi-Tenant SaaS Platform Engineering Specification

> **Scope:** End-to-end B2B/B2C SaaS platform architecture — tenant lifecycle, workspaces/memberships, RBAC/SSO/SCIM, plan entitlements, quotas, onboarding, feature flags, impersonation, custom domains, and offboarding.  
> **Companion Specs:** [multi-tenancy.md](../backend/multi-tenancy.md) · [auth.md](../backend/auth.md) · [billing.md](./billing.md) · [rate-limiting.md](../backend/rate-limiting.md)

---

## 1. Core Identity & Tenancy Data Model

Decouple **Users** (global human identities) from **Tenants/Workspaces** (billing, security, and data isolation boundaries) via a join entity (`tenant_memberships`). A single user can belong to multiple organizations with different roles in each!

| Table | Key Columns & Constraints |
|---|---|
| `tenants` | `id UUID PK`, `slug TEXT UNIQUE` (reserved-word protected!), `name`, `status` (`provisioning | active | past_due | suspended | pending_deletion | deleted`), `isolation_tier` (`pool | silo`), `data_region`, `plan_id`, `trial_ends_at`, `created_at` |
| `users` | `id UUID PK`, `email_normalized TEXT UNIQUE`, `email_verified_at`, `password_hash` (nullable for SSO-only), `mfa_enabled`, `locale`, `last_login_at` |
| `tenant_memberships` | `PK (tenant_id, user_id)`, `role_id`, `status` (`active | invited | suspended`), `joined_at`, `permissions_version INT` (bump on role change to invalidate caches immediately!) |
| `roles` / `permissions` | System roles (`owner`, `admin`, `member`, `viewer`, `billing_admin`) + optional enterprise custom roles per `tenant_id` |
| `invitations` | `id`, `tenant_id`, `email_normalized`, `role_id`, `token_hash UNIQUE`, `invited_by`, `expires_at`, `accepted_at`, `revoked_at` |
| `tenant_domains` | `id`, `tenant_id`, `hostname UNIQUE`, `verification_token`, `verified_at`, `tls_status` (`pending | active | failed`), `is_primary` |
| `tenant_sso_configs` | `tenant_id PK`, `protocol` (`oidc | saml`), `enforced BOOLEAN`, `issuer_url`, `client_id`, `secret_ciphertext`, `metadata_xml_or_url`, `verified_domains TEXT[]` |
| `feature_entitlements` | `tenant_id`, `feature_key`, `limit_value BIGINT NULL` (null = unlimited), `enabled BOOLEAN`, `source` (`plan | addon | override`), `expires_at` |

### Reserved Slugs Protection
Block reserved tenant slugs/subdomains (`www`, `api`, `app`, `admin`, `auth`, `mail`, `status`, `docs`, `cdn`, `billing`, `support`, `webhook`, `static`, `assets`, `root`) at Zod validation + DB `CHECK` / seed table to prevent subdomain takeover and phishing!

---

## 2. Complete Tenant Lifecycle State Machine

```mermaid
stateDiagram-v2
  [*] --> Provisioning
  Provisioning --> Active : provision_complete(seed_roles, defaults)
  Provisioning --> Failed : rollback_cleanup
  Active --> PastDue : subscription_payment_failed
  PastDue --> Active : payment_recovered
  PastDue --> Suspended : grace_period_expired(read_only)
  Active --> Suspended : admin_suspend_abuse
  Suspended --> Active : reactivate
  Active --> PendingDeletion : owner_request_delete(step_up_mfa)
  Suspended --> PendingDeletion : owner_or_retention_policy
  PendingDeletion --> Active : cancel_within_grace_window
  PendingDeletion --> Deleted : purge_and_crypto_shred
```

### Mandatory Lifecycle Rules
1. **Idempotent Provisioning:** Signup creates `user` + `tenant` + `owner` membership + default roles + default chart/pipeline/settings + trial subscription **inside one atomic flow** (keyed by `Idempotency-Key` so double-submit never orphans duplicate orgs).
2. **Last-Owner Protection:** Never allow demoting or removing the **last active `owner`** of a tenant (`409 Conflict`: transfer ownership first!).
3. **Graceful Suspension (`PastDue`):** Never wipe data or hard-lock exports immediately on failed card renewal. Put tenant into soft **read-only mode** (allow billing updates, data export, and reading existing records) during dunning grace period.
4. **GDPR-Safe Offboarding & Deletion:**
   - Require `owner` role + step-up MFA + typed workspace confirmation name.
   - Enter `pending_deletion` cooling window (e.g., 14–30 days) allowing recovery from accidental clicks.
   - Final purge job exports legal/tax-required billing invoices to restricted archival store, deletes/anonymizes all tenant PII across PostgreSQL + Redis + S3 + search indexes + queues (or **crypto-shreds per-tenant DEK**), revokes API keys/webhooks/sessions, and writes immutable completion certificate to audit log.

---

## 3. Entitlements, Plan Gating & Atomic Quota Enforcement

Never scatter `if (tenant.plan === 'pro')` checks across 50 files! Centralize behind a single **Entitlement Service**:
- `entitlements.requireFeature(tenantId, 'sso_saml')` → `403` with RFC 9457 `code: 'PLAN_UPGRADE_REQUIRED'` and upgrade metadata.
- **Seat / Resource Quotas:** Enforce under transaction lock (`FOR UPDATE` on `tenant_usage_counters` or `tenant` row) so two simultaneous invites cannot push a 5-seat plan to 6 active seats!
  ```sql
  UPDATE tenant_usage_counters
  SET used = used + 1, updated_at = NOW()
  WHERE tenant_id = $1 AND metric_key = 'seats' AND used < limit_value
  RETURNING used, limit_value;
  ```
- **Downgrade Handling:** Clearly handle over-quota states on downgrade (never silently delete existing customer records — block *new* creation above limit and show actionable remediation banner).

---

## 4. Enterprise Readiness: SSO, SCIM, Custom Domains & Safe Impersonation

- **OIDC / SAML SSO:** Verify cryptographic assertions strictly (issuer, audience, `InResponseTo`, signature, expiration); prevent account pre-hijacking by matching only verified domain ownership (DNS TXT record verified!) before linking SSO-enforced domains.
- **SCIM 2.0 Provisioning:** Bearer token scoped per tenant; automated deprovisioning (`active: false`) **immediately** sets membership `suspended`, bumps `permissions_version`, and revokes all active sessions & WebSockets!
- **Custom Domains:** Require DNS TXT ownership proof before routing tenant traffic; issue automated TLS (ACME/Cloudflare for SaaS); **strictly isolate session cookies** per hostname so a custom domain can never share cookies with the main app origin.
- **Support Impersonation (Break-Glass — Heavily Audited):**
  - Strictly disabled unless authorized support role + ticket reference ID + explicit duration (`<= 30 min`) + customer opt-in/approval policy.
  - Mints a distinct scoped token carrying `act` (impersonator admin ID) alongside `sub` (target user ID).
  - Displays an un-dismissible high-contrast banner ("Viewing as X — Exit").
  - Logs **every** read/mutation during impersonation to `audit_logs` with both `actor_id` and `impersonated_by`.
  - Blocks sensitive actions during impersonation by default (changing password/MFA, creating API keys, modifying billing/bank accounts, deleting tenant).

---

## 5. Operational & Security Failure Modes

| Failure Mode | Mitigation |
|---|---|
| Cross-tenant leak via shared cache/DB/storage | Mandatory RLS + composite FKs + `t:{tenantId}:` key prefix + automated CI isolation suite. |
| Race condition bypasses seat/usage quota | Atomic conditional `UPDATE ... WHERE used < limit_value` inside DB transaction. |
| Subdomain phishing via tenant slug `billing` | Strict reserved-slug blocklist enforced at API + DB layer. |
| Fired employee keeps access via old JWT | Short JWT TTL (`<= 15m`) + SCIM/remove bumps `permissions_version` + Redis revocation push to WS. |
| Unaudited admin "god mode" access | Break-glass impersonation with ticket ID, 30m TTL, banner, blocked sensitive ops, dual-actor audit log. |
| Noisy neighbor degrades all tenants | Tenant-scoped rate limits, DB `statement_timeout`, queue fair-scheduling, enterprise silo escape hatch. |
| Incomplete GDPR deletion leaves S3/search residue | Centralized tenant table/store manifest verified by automated deletion integration test. |
