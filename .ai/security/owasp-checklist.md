# OWASP Pre-Merge & Pre-Release Security Checklist

> **Usage:** Run every item before merging sensitive features and before every production release. Mark `[x]` verified, `[N/A]` not applicable (with reason), or `[BLOCK]` failing control.

---

## 1. Access Control & Multi-Tenancy (A01 / API1 / API5)
- [ ] Every non-public endpoint requires verified authentication and explicit permission check (deny by default).
- [ ] Every single-record read, update, and delete scopes by `tenantId` **and** ownership/ABAC predicate.
- [ ] Cross-tenant negative tests exist and pass (Tenant A token with Tenant B resource ID returns `404`).
- [ ] Admin/back-office endpoints require elevated role + MFA session flag.
- [ ] Database RLS policies enabled and tested for multi-tenant tables (app role has no `BYPASSRLS`).
- [ ] Cache keys, object storage paths, and queue payloads all include `tenantId`.

## 2. Authentication, Sessions & Passwords (A07 / API2)
- [ ] Passwords hashed with Argon2id (`m>=65536, t>=3, p>=1`) or bcrypt (`cost>=12`).
- [ ] Password policy requires ≥ 12 chars (max ≥ 128), allows passphrases/Unicode, checks breached passwords.
- [ ] Login, signup, and password reset return generic messages with constant-time handling (no user enumeration).
- [ ] Session ID rotated on login, MFA verification, and privilege escalation; invalidated server-side on logout.
- [ ] Cookies set `Secure`, `HttpOnly`, `SameSite=Lax` (or `Strict`), and `__Host-` prefix where path is `/`.
- [ ] JWTs pin explicit allowed asymmetric algorithm (`EdDSA`/`ES256`/`RS256`), verify `iss`/`aud`/`exp`/`nbf`, and reject `none`/HS256 confusion.
- [ ] Refresh tokens rotate on use with reuse detection revoking the entire token family.
- [ ] MFA enforced for administrators and privileged billing/security roles.

## 3. Input Validation & Injection Defense (A03 / API3)
- [ ] All inputs (body, query, headers, path params, webhooks, files, env vars) validated with strict allowlist schemas (`.strict()`).
- [ ] Zero raw `req.body` / `$request->all()` passed directly to ORM create/update calls (mass assignment prevented).
- [ ] Zero string-interpolated SQL; dynamic `ORDER BY`/column/table identifiers mapped through closed allowlists.
- [ ] Zero MongoDB operator injection (scalars enforced, `$where`/`$function` forbidden).
- [ ] Zero `eval`, `new Function`, unsafe YAML/XML/PHP deserialization, or shell-interpolated `exec()`.
- [ ] User-provided HTML/SVG sanitized with DOMPurify or rendered purely as escaped text; zero unsafe `dangerouslySetInnerHTML`/`innerHTML`.
- [ ] Response DTOs explicitly select fields (never leak `passwordHash`, tokens, internal flags, or cross-tenant IDs).

## 4. Cryptography, Secrets & Privacy (A02)
- [ ] Gitleaks / secret scanner passes with zero findings across repo and git history.
- [ ] Production secrets loaded from Vault/KMS/secret manager; zero `.env` files committed.
- [ ] Sensitive columns requiring field-level encryption use AES-256-GCM with CSPRNG 96-bit nonce and AAD.
- [ ] All tokens, OTPs, reset codes, and nonces use OS CSPRNG (`crypto.randomBytes`, `random_bytes`).
- [ ] `Math.random()`, MD5, SHA-1, ECB mode, and hardcoded IVs are absent from security paths.
- [ ] TLS 1.2+ (1.3 preferred) enforced on ingress and internal database/service connections.

## 5. Browser, Headers & CSRF (A05)
- [ ] `Strict-Transport-Security: max-age=63072000; includeSubDomains; preload` enabled over HTTPS.
- [ ] Strict `Content-Security-Policy` with nonce/hash (no `unsafe-eval`, no wildcards, `frame-ancestors 'none'`).
- [ ] `X-Content-Type-Options: nosniff`, `Referrer-Policy: strict-origin-when-cross-origin`, and strict `Permissions-Policy`.
- [ ] CORS uses explicit origin allowlist; `credentials: true` never paired with `*` or reflected `Origin`.
- [ ] Anti-CSRF defense active on all cookie-authenticated mutations (`SameSite` + `Origin`/`Sec-Fetch-Site` + token).
- [ ] Private/authenticated responses emit `Cache-Control: no-store`.

## 6. SSRF, Uploads & External Integrations (A10 / API7 / API10)
- [ ] Outbound HTTP clients taking dynamic URLs validate scheme (`https:`), host allowlist, resolved IP (blocking private/loopback/metadata IPs), and re-validate redirects.
- [ ] Uploads verify magic bytes, enforce byte-size caps, re-encode images, store under generated UUID keys outside webroot, and serve from a separate domain with `Content-Disposition: attachment`.
- [ ] Incoming webhooks verify HMAC-SHA256 over **raw bytes** using constant-time comparison with timestamp replay window (≤ 5 min) and event ID deduplication.
- [ ] Third-party API responses parsed with strict schemas and bounded timeouts/retries.

## 7. Business Logic, Rate Limiting & Resilience (A04 / API4 / API6)
- [ ] Rate limiting enabled on auth, OTP, password reset, signup, search, export, and expensive mutations.
- [ ] Body size limits, query timeouts, array length caps, and pagination ceilings (`max <= 100`) enforced.
- [ ] Non-idempotent financial/order `POST` endpoints enforce `Idempotency-Key` atomically.
- [ ] Currency, tax, discount, and ledger math uses integer minor units or fixed-precision `DECIMAL` (never IEEE-754 float).
- [ ] State transitions validated atomically inside DB transactions (`WHERE status = <expected>`).

## 8. Supply Chain, Configuration & Logging (A06 / A08 / A09)
- [ ] Lockfiles committed and CI uses frozen installs; zero unreviewed critical/high CVEs.
- [ ] Container runs as non-root with minimal image and read-only filesystem where possible.
- [ ] Debug flags, stack traces, Swagger/Playground (public), and default accounts disabled in prod.
- [ ] Structured JSON audit logs record `requestId`, `tenantId`, `actorId`, action, outcome, and IP without logging secrets, cookies, tokens, passwords, or full PII/PAN.
- [ ] Alerts wired for `401`/`403`/`429` spikes, webhook signature failures, and critical exceptions.

---

## Final Release Sign-Off

- **Release / Commit SHA:** `<SHA>`
- **Reviewer:** `<NAME>`
- **Date:** `<YYYY-MM-DD>`
- **Open Exceptions / Risk Acceptance:** `<NONE | LINK_TO_ADR>`
