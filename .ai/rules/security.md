# Rule: Security (Zero Exceptions)

> **Authority:** Highest-priority rule file in `.ai/rules/`. If any convenience, style, or performance rule conflicts with this file, **security wins**.  
> **Standards:** OWASP Top 10 (2021/2025), OWASP API Security Top 10 (2023), OWASP ASVS Level 2.  
> **Deep dives:** [../security/README.md](../security/README.md), [../security/owasp-top10.md](../security/owasp-top10.md), [../security/owasp-checklist.md](../security/owasp-checklist.md).

---

## 1. Ten Hard Security Gates (`MUST`)

1. **Server-side authorization on every endpoint & Server Action.** Check (a) authenticated principal, (b) permission/role (RBAC/ABAC), (c) **tenant scope**, and (d) **object ownership** (prevents BOLA/IDOR & broken function-level auth).
2. **Never trust client-supplied authority fields.** Ignore or reject client-sent `tenantId`, `userId`, `ownerId`, `role`, `permissions`, `isAdmin`, `price`, `discount`, `taxAmount`, `total`, or `status` transitions. Derive from server session and authoritative DB state.
3. **Parameterized queries only.** Zero string concatenation or template interpolation for SQL identifiers/values, LDAP, XPath, or shell commands. For dynamic SQL `ORDER BY` / column names, validate strictly against a compile-time `Map` / `Set` allowlist.
4. **NoSQL operator injection defense.** Never pass raw `req.body` or `req.query` objects directly into MongoDB filters (`find`, `findOne`, `updateOne`, `aggregate`). Validate exact scalar types with Zod and strip `$`-prefixed keys.
5. **Password & token cryptography.**
   - Passwords: **Argon2id** (preferred: `m=65536,t=3,p=1` min) or **bcrypt** (cost `>= 12`). Never MD5, SHA1, SHA256, or plaintext.
   - Tokens/OTPs/reset links: `crypto.randomBytes(32)` or CSPRNG, stored **hashed** (SHA-256) with short TTL and single-use invalidation.
   - Constant-time comparison (`crypto.timingSafeEqual` / `hash_equals`) for HMAC webhook signatures, API keys, and tokens.
6. **Session & JWT hardening.**
   - Web sessions/refresh tokens: `HttpOnly`, `Secure`, `SameSite=Lax` (or `Strict`) cookies — **never** `localStorage` or `sessionStorage`.
   - Mobile tokens: OS Keychain / Keystore via `expo-secure-store` or `react-native-keychain` — **never** `AsyncStorage`.
   - JWTs: explicit algorithm allowlist (`RS256`/`EdDSA`/`HS256` with >=256-bit key), never accept `alg: none`, validate `iss`, `aud`, `exp`, `nbf`, keep access TTL short (`<= 15m`), rotate refresh tokens with reuse detection.
7. **Output encoding & XSS / injection prevention.** Never pass untrusted data to `dangerouslySetInnerHTML`, `innerHTML`, `outerHTML`, `document.write`, `eval`, `new Function`, or unsanitized Markdown/SVG. Validate dynamic URLs to allow only `https:`, `http:`, `mailto:` (block `javascript:` and `data:` HTML/SVG).
8. **SSRF protection.** Any server-side fetch to a user-provided URL must validate scheme (`https:` only where possible), resolve DNS, reject loopback/link-local/RFC1918/IPv6-ULA/cloud-metadata (`169.254.169.254`) ranges, disable unrestricted redirects, and enforce timeout + max response bytes.
9. **File upload hardening.** Enforce max size, verify real MIME via magic bytes (not `Content-Type` header or extension alone), generate random UUID storage keys (never user filenames), store outside web root / private object storage, serve downloads with `Content-Disposition: attachment` and `X-Content-Type-Options: nosniff`.
10. **Secrets & PII hygiene.** Zero secrets in code, git history, client bundles (`NEXT_PUBLIC_*`, `VITE_*`, `EXPO_PUBLIC_*`), logs, error payloads, or analytics events. Redact `authorization`, `cookie`, `password`, `token`, `secret`, `ssn`, card PANs, and API keys at logger serialization level.

---

## 2. Multi-Tenant & Financial Security Rules

- Every DB query, update, delete, cache key (`t:${tenantId}:...`), queue payload, and object-storage prefix (`tenants/${tenantId}/...`) `MUST` include the authenticated `tenantId`.
- Enforce PostgreSQL **Row-Level Security (RLS)** where supported as defense-in-depth alongside repository-level scoping.
- Verify webhook signatures against the **raw unparsed request body** with timestamp replay protection (e.g., `<= 5m` tolerance) and idempotent event ID storage.
- Never log full payment details; store tokenized provider references only (PCI DSS scope minimization).

---

## 3. HTTP Security Headers & Transport

- HTTPS / TLS 1.2+ only; HSTS (`max-age=63072000; includeSubDomains`).
- Strict `Content-Security-Policy` (nonce-based scripts where possible, no unsafe `eval`), `X-Content-Type-Options: nosniff`, `Referrer-Policy: strict-origin-when-cross-origin`, `Permissions-Policy`, `frame-ancestors 'none'` (unless explicitly embedding).
- CORS: explicit origin allowlist; **never** reflect `Origin` header with `Access-Control-Allow-Credentials: true` and never use `*` for credentialed APIs.
- CSRF protection on all cookie-authenticated state-changing endpoints (SameSite + Origin check + CSRF token for cross-site risk).

---

## 4. Forbidden Patterns (Instant Review BLOCKER)

- Raw SQL interpolation: `` `SELECT * FROM users WHERE email = '${email}'` ``
- Dynamic shell execution with user input: `exec(\`convert ${filename}\`)` → use `execFile(bin, [arg], { shell: false })`
- Missing `tenant_id` in single-record `WHERE id = $1`
- Disabling TLS verification (`NODE_TLS_REJECT_UNAUTHORIZED=0`, `CURLOPT_SSL_VERIFYPEER => false`)
- `helmet` disabled, stack traces returned in prod, rate limiting omitted on auth/OTP/reset/billing endpoints
- Reading `req.body` directly into ORM `.create(req.body)` / `Model::create($request->all())` (mass assignment)

---

## 5. Verification Gate
- `gitleaks detect` clean (0 findings).
- Dependency vulnerability audit (`pnpm audit --prod` / `composer audit`) triaged with zero unmitigated critical/high issues.
- Automated auth/tenant-isolation tests prove Tenant A receives `404`/`403` when reading, updating, or deleting Tenant B resources.
- Run [../security/owasp-checklist.md](../security/owasp-checklist.md) before release.
