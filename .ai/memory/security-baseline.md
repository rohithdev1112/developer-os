# Memory: Security Baseline (ASVS L2 Target)

> **Purpose:** Durable security architecture baseline applied to all production web, API, mobile, PHP, and multi-tenant SaaS systems.  
> **Companion:** [../rules/security.md](../rules/security.md), [../security/README.md](../security/README.md), [../../SECURITY.md](../../SECURITY.md).

---

## 1. Authentication & Session Baseline

- **Password hashing:** Argon2id (`m=65536, t=3, p=1` minimum) or bcrypt (`cost >= 12`). Check against breached-password lists on signup/change where feasible.
- **MFA:** Support TOTP / WebAuthn (Passkeys) for admin, billing, and privileged ERP/CRM roles.
- **Brute-force & credential stuffing:** Per-account + per-IP rate limiting, progressive backoff, generic auth error messages ("Invalid email or password" — zero user enumeration).
- **Web sessions:** Opaque random 256-bit session ID stored hashed in Redis/DB, cookie flags `HttpOnly; Secure; SameSite=Lax; Path=/`. Rotate session ID on login, privilege elevation, and password reset.
- **Token lifetimes (when JWT/OIDC used):** Access token `<= 15m`; refresh token rotating, single-use, family reuse revocation; mobile tokens in OS Keychain/Keystore.
- **Password reset / email verify:** Single-use CSPRNG token (hashed in DB), TTL `<= 30m` (reset), invalidate all active sessions after password change.

---

## 2. Authorization & Multi-Tenant Isolation

- **Deny by default:** Every route requires explicit auth annotation (`public` vs authenticated + required permission).
- **RBAC + ABAC + Tenant:** Evaluate `hasPermission(actor, action, resource) && resource.tenantId === actor.tenantId`.
- **PostgreSQL RLS:** Set `SET LOCAL app.tenant_id = $1` per transaction with `FORCE ROW LEVEL SECURITY` on tenant tables so application bugs cannot leak cross-tenant rows.
- **Cross-tenant response masking:** Return `404 Not Found` for foreign-tenant IDs to prevent ID enumeration.
- **Audit trail:** Record security-critical mutations (login, logout, role change, API key create/revoke, export, invoice post/void, refund, tenant setting change) in an append-only `audit_logs` table with `actor_id`, `tenant_id`, `action`, `target_type`, `target_id`, `ip_hash`/`ip`, `request_id`, `occurred_at`, and sanitized metadata.

---

## 3. Data Protection & Cryptography

- **In transit:** TLS 1.2+ (prefer TLS 1.3), HSTS enabled, mTLS or VPN for private service-to-service traffic where applicable.
- **At rest:** Cloud/volume AES-256 encryption; column-level envelope encryption (KMS/libsodium) for highly sensitive secrets (webhook signing secrets, OAuth refresh tokens, tax IDs, bank routing data).
- **Secrets management:** Vault / AWS Secrets Manager / Doppler / GitHub Encrypted Secrets. Distinct secrets per environment (`dev`, `staging`, `prod`). Automated rotation runbook for API keys and signing keys.
- **Data minimization & privacy:** Collect only required PII, support export/deletion requests (GDPR/DPDP readiness), redact PII/PANs/tokens from logs and analytics.

---

## 4. Network, Edge & Supply Chain

- **Headers:** `CSP` (strict, nonce-based where possible), `HSTS`, `X-Content-Type-Options: nosniff`, `Referrer-Policy: strict-origin-when-cross-origin`, `Permissions-Policy`, `frame-ancestors 'none'`.
- **Supply chain:** Committed lockfiles (`pnpm-lock.yaml`, `composer.lock`), CI frozen installs (`--frozen-lockfile`), Dependabot/Renovate, `gitleaks`, `pnpm audit --prod` / `composer audit`, SBOM generation for regulated releases.
- **Containers:** Minimal pinned base images (distroless/alpine/slim), multi-stage builds, non-root user, read-only root filesystem where possible, dropped Linux capabilities.
