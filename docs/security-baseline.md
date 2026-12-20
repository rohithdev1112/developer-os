# Security Baseline Guide

Operational summary of the **Enterprise Developer OS Security Baseline** aligned with **OWASP Top 10**, **OWASP API Security Top 10**, and **OWASP ASVS Level 2** (with targeted L3 controls on auth, multi-tenancy, and billing).

> Normative policy lives in [SECURITY.md](../SECURITY.md) and [ADR-0002](../architecture/adr/0002-security-by-default-baseline.md).

---

## 1. Access Control & Multi-Tenancy (OWASP A01 / API1 / API5)

- **Server-side authorization on every route, resolver, Server Action, and job.** Deny by default; fail closed if policy evaluation errors or lacks context.
- **Never trust client identifiers** for `tenantId`, `userId`, `role`, `price`, `discount`, or ownership. Derive identity and tenant membership exclusively from verified server-side session/token claims and DB membership tables.
- **Defense in depth:** Combine application RBAC/ABAC checks with **PostgreSQL `FORCE ROW LEVEL SECURITY`**, composite FKs `(tenant_id, id)`, and tenant-prefixed Redis/S3/search keys.
- **Prevent BOLA/IDOR:** Add automated negative tests proving Tenant A / User A cannot read, mutate, export, or delete Tenant B / User B resources by guessing IDs.

---

## 2. Authentication, Sessions & Cryptography (OWASP A02 / A07)

- **Passwords:** Hash with **Argon2id** (preferred) or bcrypt (`cost >= 12`). Check breached-password lists on signup/change; enforce minimum length `>= 12` chars; support passkeys/MFA (TOTP/WebAuthn) for admins and regulated accounts.
- **Web Sessions:** Opaque server-side sessions (Redis/DB) or short-lived JWT (`<= 15 min`) + rotated refresh tokens with reuse detection. Deliver via `HttpOnly; Secure; SameSite=Lax` cookies (CSRF-protected on state changes). **Never `localStorage`.**
- **JWT Verification:** Pin explicit allowlisted asymmetric/symmetric algorithm (`alg`), never accept `none`, always verify `iss`, `aud`, `exp`, `nbf`.
- **Encryption:** TLS 1.3 (minimum 1.2) in transit; KMS-backed AES-256-GCM at rest for DB, backups, and sensitive secrets (e.g., OAuth refresh tokens). Generate random tokens/IDs via CSPRNG (`crypto.randomBytes` / `random_bytes`).

---

## 3. Injection, Input Validation & Output Encoding (OWASP A03 / API8)

- **SQL:** Bound/parameterized queries only. Allowlist dynamic `ORDER BY` / column names.
- **NoSQL (MongoDB):** Reject keys starting with `$` or containing `.`; never forward raw `req.body` into query operators.
- **Command / OS:** Avoid shell execution; if unavoidable, pass argument arrays (`execFile`/`spawn` with `shell: false`, Symfony Process array syntax) with strict allowlist validation.
- **XSS:** Rely on React/Blade auto-escaping; forbid `dangerouslySetInnerHTML`/`innerHTML`/`{!! !!}` unless sanitized through DOMPurify allowlist. Block `javascript:`/`data:` URLs.
- **Mass Assignment (API3):** Strict allowlist schemas (Zod `.strict()`, Laravel `FormRequest::validated()` + `$fillable`). Never bind `req.body` directly to ORM models.
- **SSRF (API7):** Outbound URL fetchers and webhook dispatchers validate scheme (`https`), resolve IP at connect time, block loopback/RFC1918/link-local (`169.254.169.254`), and restrict redirects.

---

## 4. Mandatory HTTP Security Headers

Apply at CDN/Nginx/App layer:

| Header | Baseline Value |
|---|---|
| `Strict-Transport-Security` | `max-age=31536000; includeSubDomains; preload` |
| `Content-Security-Policy` | Nonce-based `default-src 'self'; object-src 'none'; base-uri 'self'; frame-ancestors 'none'` (tune minimally for required CDNs/PSPs) |
| `X-Content-Type-Options` | `nosniff` |
| `Referrer-Policy` | `strict-origin-when-cross-origin` |
| `Permissions-Policy` | Disable unused sensors (`camera=(), microphone=(), geolocation=()`) |

Also disable `X-Powered-By` and verbose server version banners.

---

## 5. Secrets, Supply Chain & Logging

- **Secrets:** Managed in secret manager/vault or encrypted CI env. Pre-commit + CI `gitleaks` using [`.gitleaks.toml`](../.gitleaks.toml). Rotate immediately if ever exposed—deleting a commit is not enough.
- **Supply Chain:** Committed lockfiles, exact CI installs (`pnpm install --frozen-lockfile`, `npm ci`, `composer install --no-dev --prefer-dist`), Dependabot, `audit`, CodeQL/SAST, and Trivy container image scanning.
- **Security Audit Logging:** Immutable append-only audit events for login/logout/failures, MFA changes, role/permission updates, tenant switching, exports, API key creation, billing/invoice postings, and admin impersonation. Redact all credentials, tokens, PAN/CVV, and unnecessary PII.

---

## 6. Verification Checklists

- [Security Audit Checklist](../checklists/security-audit.md)
- [OWASP ASVS L2 Checklist](../checklists/owasp-asvs.md)
- [Pre-Commit Checklist](../checklists/pre-commit.md)
- [Security Assessment Template](./templates/security-assessment.md)
