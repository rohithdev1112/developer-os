# Authentication, Sessions & Authorization Architecture

> **Scope:** Production identity, password hashing, MFA, sessions/JWT rotation, RBAC/ABAC, API keys, and OAuth/OIDC.  
> **Companion Specs:** [multi-tenancy.md](./multi-tenancy.md) · [rate-limiting.md](./rate-limiting.md) · [error-handling.md](./error-handling.md) · [logging.md](./logging.md)

---

## 1. Zero-Trust Identity Principles

1. **Deny by default.** Every route requires authenticated context AND explicit permission check unless explicitly marked `@public`.
2. **Server-side authorization on every read & mutation.** Verify role/permission + `tenantId` scope + object ownership (defeats BOLA/IDOR and BFLA). Never trust client-supplied `userId`, `tenantId`, or `role`.
3. **Authentication ≠ Authorization.** Verify *who* the caller is (`401`), then verify *what* they can perform on *this* resource in *this* tenant (`403` or `404` to hide cross-tenant existence).
4. **Never store credentials or tokens insecurely.** Web apps use `HttpOnly; Secure; SameSite=Lax` cookies (never `localStorage`/`sessionStorage` for JWTs or refresh tokens). Mobile uses Keychain / Keystore / `SecureStore`.

---

## 2. Password Storage & Credential Lifecycle

- **Hashing algorithm:** **Argon2id** (RFC 9106) with minimum parameters `memoryCost: 65536` (64 MiB), `timeCost: 3`, `parallelism: 1` (fallback: `bcrypt` cost `>= 12` only if Argon2 unavailable). Never SHA-256, SHA-1, or MD5.
- **Rehashing on login:** Check stored PHC parameters; transparently rehash if current target parameters are stronger.
- **Policy:** Minimum 12 characters (max 128 to prevent hashing DoS), allow passphrases and all printable Unicode, check against breached-password corpora (k-anonymity HIBP API) rather than arbitrary symbol rules.
- **Timing-safe login:** Even when a user email does not exist, verify against a dummy Argon2id hash so response latency does not leak account existence.
- **Reset & Invite tokens:** Generate 256-bit cryptographically random tokens (`crypto.randomBytes(32).toString('base64url')`), store only **SHA-256 hash** in DB, single-use (`consumed_at`), short TTL (15–30 min for reset, 72 hr for invite), revoke all active sessions on password reset/change.

---

## 3. Sessions vs JWT Architecture

### Preferred Default for Web Apps: Opaque Server-Side Sessions
- Store `sha256(sessionToken)` in PostgreSQL (or Redis primary with DB persistence).
- Cookie flags: `HttpOnly; Secure; SameSite=Lax; Path=/` (prefix `__Host-sid` on HTTPS root domains to block subdomain cookie injection).
- Rotate session ID on login, MFA elevation, and privilege change (prevents session fixation).
- Instant revocation on logout, password change, suspicious IP shift, or offboarding.
- Enforce CSRF protection on cookie-authenticated mutations: `SameSite=Lax` + strict `Origin`/`Referer` allow-list + synchronizer token or double-submit signed header for cross-origin API setups.

### Stateless Access JWT + Rotating Refresh Token (Mobile / Multi-Service / API)
- **Access Token:** Asymmetric signature (**EdDSA / Ed25519** or **ES256** — never `HS256` shared across untrusted services, never accept `alg: "none"`). TTL: `5–15 minutes`. Minimal claims: `iss`, `aud`, `sub`, `tid` (tenantId), `sid` (sessionId), `jti`, `iat`, `exp`, `scope`. Never store PII or mutable huge permission arrays inside JWT.
- **Refresh Token:** Opaque 256-bit random string stored hashed in `refresh_tokens` table with `family_id`, `parent_id`, `expires_at`, `revoked_at`.
  - **Rotation & Reuse Detection:** Every refresh mints a new token and marks the previous one `rotated_at`. If an already-rotated token is presented again, **revoke the entire `family_id` immediately**, log a security event (`TOKEN_REUSE_DETECTED`), and force re-authentication.
- Always pin expected `algorithms`, `issuer`, `audience`, and small `clockTolerance` (max 5–10s) during verification.

```ts
import { jwtVerify, createRemoteJWKSet } from 'jose';
import { Errors } from '../errors/app-error.js';

export interface VerifiedAccessClaims {
  readonly userId: string;
  readonly tenantId: string;
  readonly sessionId: string;
  readonly scopes: readonly string[];
}

export function createJwtVerifier(config: {
  jwksUrl: URL;
  issuer: string;
  audience: string;
}) {
  const jwks = createRemoteJWKSet(config.jwksUrl);

  return async (bearerToken: string): Promise<VerifiedAccessClaims> => {
    try {
      const { payload } = await jwtVerify(bearerToken, jwks, {
        issuer: config.issuer,
        audience: config.audience,
        algorithms: ['EdDSA', 'ES256'],
        clockTolerance: 5,
      });

      if (
        typeof payload.sub !== 'string' ||
        typeof payload['tid'] !== 'string' ||
        typeof payload['sid'] !== 'string'
      ) {
        throw Errors.unauthorized('Token is missing required claims.');
      }

      const rawScope = typeof payload['scope'] === 'string' ? payload['scope'] : '';
      return {
        userId: payload.sub,
        tenantId: payload['tid'],
        sessionId: payload['sid'],
        scopes: rawScope ? rawScope.split(' ') : [],
      };
    } catch (err) {
      throw Errors.unauthorized('Invalid or expired authentication token.');
    }
  };
}
```

---

## 4. API Keys (Machine-to-Machine & Partner Access)

- Format with prefix + checksum for secret-scanning: `dos_live_<8-char-id>_<32-byte-base62-secret>`.
- Store `key_prefix` (for lookup & UI display), `secret_hash` (SHA-256 of high-entropy random secret with pepper or HMAC-SHA256), `tenant_id`, `scopes[]`, `expires_at`, `last_used_at`, `revoked_at`.
- Show plaintext secret **exactly once** at creation. Never log or cache in idempotency store.
- Compare hashes with `crypto.timingSafeEqual`. Support zero-downtime key rotation (two active keys simultaneously).

---

## 5. Authorization Model (RBAC + ABAC + Tenant Policy)

```ts
export type Permission =
  | 'invoice:read'
  | 'invoice:create'
  | 'invoice:issue'
  | 'invoice:void'
  | 'ledger:post'
  | 'member:invite'
  | 'billing:manage';

export interface AuthContext {
  readonly userId: string;
  readonly tenantId: string;
  readonly roleIds: readonly string[];
  readonly permissions: ReadonlySet<Permission>;
  readonly authMethod: 'session' | 'jwt' | 'api_key';
  readonly mfaVerified: boolean;
  readonly requestId: string;
}

export function assertPermission(ctx: AuthContext, required: Permission): void {
  if (!ctx.permissions.has(required)) {
    throw Errors.forbidden(`Missing required permission: ${required}`);
  }
}
```

- Enforce step-up MFA (`mfaVerified && recentAuthWithin(10m)`) for sensitive actions: changing payout bank details, deleting tenant, exporting PII, issuing API keys, modifying SSO/SAML config.
- Keep policy evaluation pure and unit-tested (`can(actor, action, resource)`).
- Always combine permission check with tenant/ownership predicate inside the SQL query itself (`WHERE tenant_id = $1 AND id = $2`).

---

## 6. MFA, SSO & Audit Logging

- Support **Passkeys / WebAuthn** (phishing-resistant, preferred) and **TOTP (RFC 6238)** with single-use hashed recovery codes. Encrypt TOTP secrets at rest with envelope encryption (KMS + AES-256-GCM).
- Emit immutable audit events (`auth.login.succeeded`, `auth.login.failed`, `auth.mfa.enrolled`, `auth.token_reuse.detected`, `rbac.role.changed`, `api_key.created`, `api_key.revoked`) containing actor, tenant, IP, user-agent, correlation ID, and timestamp — **never** passwords, OTPs, or tokens.

---

## 7. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Refresh token replay steals session | Token family rotation + immediate family revocation on reuse. |
| JWT algorithm confusion (`none` / HS256) | Explicit `algorithms: ['EdDSA', 'ES256']` allow-list + asymmetric keys. |
| Subdomain cookie fixation/hijack | Use `__Host-` prefix (`Secure; Path=/; HttpOnly`, no `Domain`). |
| Horizontal privilege escalation (IDOR) | Bind every query to authenticated `ctx.tenantId` + PostgreSQL RLS. |
| Account enumeration | Uniform error message + timing-safe dummy Argon2id check on missing user. |
| Privileged session lingers after offboarding | Check session/membership revocation version in Redis/DB on sensitive writes and short access TTL (`<= 15m`). |
