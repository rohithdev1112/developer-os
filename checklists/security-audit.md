# Security Audit Checklist

Actionable review checklist aligned with **OWASP Top 10**, **OWASP API Security Top 10**, and **ASVS Level 2**. Every item must pass or have a documented, time-boxed exception signed by the security owner.

---

## Authentication, Sessions & Identity `[BLOCKER]`

- [ ] Passwords hashed with Argon2id (or bcrypt cost >= 12); no MD5/SHA1/SHA256.
- [ ] Login, reset, OTP, and MFA endpoints protected by rate limiting, account throttling, and generic anti-enumeration messages.
- [ ] Password reset / magic-link tokens generated with CSPRNG (>= 128 bits entropy), stored hashed, single-use, short TTL (<= 15–30 min).
- [ ] Web auth uses `HttpOnly; Secure; SameSite=Lax` cookies (+ CSRF defense) — zero tokens in `localStorage`/`sessionStorage`.
- [ ] Mobile tokens stored exclusively in Keychain / Keystore / SecureStore — never `AsyncStorage`.
- [ ] JWT verification pins allowlisted algorithm, rejects `none`, checks `iss`/`aud`/`exp`/`nbf`, supports key rotation and revocation.
- [ ] MFA enforced for privileged/admin roles; session ID rotated on login and privilege escalation.

## Authorization & Multi-Tenant Isolation `[BLOCKER]`

- [ ] Server-side authorization enforced on every private read, mutation, export, Server Action, GraphQL resolver, and background job (fail closed).
- [ ] BOLA/IDOR prevented: resource lookup always includes verified tenant/owner predicate (never trust client `tenantId`, `userId`, or `role`).
- [ ] PostgreSQL `FORCE ROW LEVEL SECURITY` active using `SET LOCAL app.tenant_id` under non-superuser, non-`BYPASSRLS` runtime role.
- [ ] Redis keys, S3/object storage paths, search indexes, and queue envelopes strictly tenant-scoped.
- [ ] Support/admin impersonation requires JIT elevation, ticket reason, time-boxed token, and immutable audit log.

## Injection, Validation & Data Exposure `[BLOCKER]`

- [ ] Parameterized queries / bound statements everywhere; zero SQL string interpolation; dynamic `ORDER BY` / filter fields strictly allowlisted.
- [ ] MongoDB inputs sanitized/typed to reject `$` operator injection and `.` path traversal.
- [ ] Zero unsafe OS shell execution (`eval`, `exec` with string interpolation); use argument arrays with allowlists if unavoidable.
- [ ] Output encoding enforced; no raw `dangerouslySetInnerHTML`, `innerHTML`, or unescaped Blade `{!! !!}` with untrusted input.
- [ ] Mass assignment blocked (Zod `.strict()`, Laravel `FormRequest::validated()` + explicit `$fillable`).
- [ ] API responses project explicit allowlisted DTO fields—never leak `passwordHash`, tokens, internal notes, or hidden flags.
- [ ] No stack traces, SQL errors, or internal paths returned to clients.

## SSRF, File Uploads & Webhooks `[HIGH]`

- [ ] Outbound URL fetchers / webhooks validate HTTPS scheme, resolve DNS at connect time, block loopback/RFC1918/link-local (`169.254.169.254`), and deny open redirects.
- [ ] Uploaded files validate magic bytes/MIME, cap size, rename to random UUID, scan malware, serve from separate cookie-less domain/signed URL with `Content-Disposition: attachment` where non-image.
- [ ] Inbound webhooks verify raw-body HMAC in constant time + timestamp replay window + unique event deduplication.
- [ ] Open redirects prevented by allowlisting relative same-origin redirect targets.

## Cryptography, Secrets & Supply Chain `[BLOCKER]`

- [ ] TLS 1.2/1.3 enforced everywhere; HSTS, strict CSP, `nosniff`, `Referrer-Policy`, `Permissions-Policy` verified.
- [ ] Sensitive secrets/tokens encrypted at rest with KMS-backed AES-256-GCM; zero hardcoded keys/secrets (`gitleaks` clean).
- [ ] Lockfiles committed; Dependabot, `npm/pnpm/composer audit`, CodeQL/SAST, and Trivy scans green.
- [ ] AI/MCP integrations obey [`mcp/security-policy.md`](../mcp/security-policy.md) (read-only DB roles, untrusted output handling).

## Logging & Auditability `[HIGH]`

- [ ] Security-relevant events (auth, failures, role changes, exports, impersonation, billing posts, webhook failures) logged immutably with `requestId` + `tenantId` + `actorId`.
- [ ] Automated redaction strips passwords, auth headers, cookies, tokens, PAN/CVV, SSN, and unnecessary PII from logs/traces/errors.
