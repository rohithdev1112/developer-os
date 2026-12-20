# Security Review Rubric (OWASP Top 10 / API Top 10 / ASVS L2)

> **Purpose:** Adversarial security review rubric executed on every PR touching auth, authorization, tenancy, input parsing, queries, payments, uploads, webhooks, outbound HTTP, crypto, headers, secrets, or dependencies.  
> **Enforced by:** [../agents/security.md](../agents/security.md) and [../agents/reviewer.md](../agents/reviewer.md).

---

## 1. Access Control, Authentication & Multi-Tenancy

| Severity | Defect Pattern (OWASP / CWE) | Verification Check |
|---|---|---|
| `BLOCKER` | Missing authentication or authorization on private endpoint/server action (`API1`/`API5` / `CWE-862`) | Confirm deny-by-default guard + explicit policy on every route/resolver/action |
| `BLOCKER` | BOLA/IDOR: single-record read/update/delete/export lacks `tenantId` + ownership check (`API1:2023` / `CWE-639`) | Verify DB predicate includes both `id` AND `tenantId` (plus owner/role scope); require cross-tenant test |
| `BLOCKER` | Client-trusted `role`, `tenantId`, `userId`, `price`, `discount`, `tax`, or `isAdmin` (`API3` / `CWE-602`) | Confirm identity derives solely from verified session; money recomputed from DB |
| `BLOCKER` | JWT `alg: none`, missing `iss`/`aud`/`exp`/`sig` verification, or hardcoded fallback signing secret (`CWE-347`) | Inspect JWT verify config: explicit algorithm allowlist + env-required secret |
| `BLOCKER` | Weak password hash (MD5/SHA1/SHA256/plaintext) or `Math.random()` for tokens/OTPs/reset links (`CWE-328`, `CWE-338`) | Require Argon2id (or bcrypt cost >= 12) and CSPRNG (`randomBytes`) |
| `HIGH` | Tokens/JWTs stored in `localStorage`, `sessionStorage`, or RN `AsyncStorage` (`CWE-922`) | Require `HttpOnly; Secure; SameSite` cookies (web) or Keychain/Keystore (mobile) |
| `HIGH` | Missing CSRF defense on cookie-authenticated mutations (`CWE-352`) | Verify `SameSite=Lax/Strict` + Origin/Referer check or CSRF token on unsafe verbs |
| `HIGH` | User enumeration in login/reset/signup responses or missing brute-force rate limit (`API4` / `CWE-204`) | Check uniform error copy, timing-safe dummy verify, and IP+account rate limiting |
| `HIGH` | Missing session rotation on login/privilege change or no revocation on logout/password reset (`CWE-384`) | Verify session regeneration & server-side invalidation |
| `MEDIUM` | Missing tenant prefix on Redis cache keys, search indexes, queues, or S3 paths (`CWE-639`) | Audit every cache key template, job payload, and storage path |

---

## 2. Injection, Output Encoding & Client Safety

| Severity | Defect Pattern (OWASP / CWE) | Verification Check |
|---|---|---|
| `BLOCKER` | SQL injection: string interpolation/concatenation in SQL, `DB::raw`, `whereRaw`, `orderByRaw`, Prisma `$queryRawUnsafe` (`CWE-89`) | Require bound parameters & strict allowlist for dynamic identifiers/sort columns |
| `BLOCKER` | NoSQL injection: passing `req.body`/`req.query` directly into Mongo filters (`$ne`, `$gt`, `$where`) (`CWE-943`) | Require Zod scalar typing & stripping `$`/`.` operator keys |
| `BLOCKER` | Command injection / code injection: `exec`, `shell_exec`, `eval`, `new Function`, unsafe `unserialize` (`CWE-78`, `CWE-94`) | Require `execFile` (`shell: false`) with fixed args array or pure library API |
| `BLOCKER` | Stored/Reflected XSS: `dangerouslySetInnerHTML`, `innerHTML`, `{!! $untrusted !!}`, `javascript:` href (`CWE-79`) | Require auto-escaping; verify strict `DOMPurify` allowlist only if HTML genuinely required |
| `HIGH` | Mass assignment: `.create(req.body)`, `Model::create($request->all())`, unguarded spreads into DB write (`API3` / `CWE-915`) | Require strict allowlisted DTO / `$request->validated()` + `$fillable` |
| `HIGH` | Open redirect on `returnTo`/`next` query params (`CWE-601`) | Require same-origin relative path check or explicit host allowlist |
| `HIGH` | Path traversal in file read/write/download/zip extraction (`CWE-22`) | Canonicalize path (`path.resolve`) and verify prefix inside allowed base dir; prefer UUID keys |

---

## 3. External Integrations, SSRF, Webhooks, Uploads & Payments

| Severity | Defect Pattern (OWASP / CWE) | Verification Check |
|---|---|---|
| `BLOCKER` | SSRF: fetching user-supplied URL without scheme/DNS/private-IP blocklist (`127.0.0.0/8`, `169.254.169.254`, RFC1918, IPv6 link-local) (`API7` / `CWE-918`) | Check pinned DNS resolution, allowlist `https:`, disable blind redirects, timeout + body size cap |
| `BLOCKER` | Unverified incoming webhook signature or verifying against re-serialized JSON instead of raw body (`CWE-345`) | Verify raw-body HMAC with constant-time compare (`timingSafeEqual`/`hash_equals`) + timestamp replay window (`<= 5 min`) + event ID dedup |
| `BLOCKER` | Unrestricted file upload: trusting client MIME/extension, storing in public web root, SVG XSS served inline (`CWE-434`) | Verify magic bytes, size limit, random UUID key, private bucket, `Content-Disposition: attachment` + `X-Content-Type-Options: nosniff` |
| `BLOCKER` | Raw PAN/CVV card data touching app logs/DB (PCI scope violation) or non-idempotent payment capture | Use gateway tokenization only; require `Idempotency-Key` and server-verified totals |
| `HIGH` | TLS disabled (`NODE_TLS_REJECT_UNAUTHORIZED=0`, `verify => false`) or CORS `*` with `credentials: true` | Audit HTTP clients and CORS config against explicit origin allowlist |

---

## 4. Secrets, Supply Chain, Headers & Telemetry

| Severity | Defect Pattern (OWASP / CWE) | Verification Check |
|---|---|---|
| `BLOCKER` | Hardcoded secret, API key, private cert, or credential in code/config/CI/frontend bundle (`NEXT_PUBLIC_*`/`EXPO_PUBLIC_*`) (`CWE-798`) | Run `gitleaks`; if leaked in git, trigger immediate rotation |
| `HIGH` | `CRITICAL`/`HIGH` reachable dependency CVE, unpinned action/install script, or typosquat package (`CWE-1104`) | Run `pnpm audit` / `composer audit`; verify lockfile delta |
| `HIGH` | Sensitive data (passwords, tokens, SSN, full PAN, auth headers) logged or returned in error payloads (`CWE-532`, `CWE-209`) | Verify redaction middleware and sanitized RFC 9457 errors |
| `MEDIUM` | Missing security headers (CSP, `Strict-Transport-Security`, `X-Frame-Options`/`frame-ancestors`, `X-Content-Type-Options`, `Referrer-Policy`) | Inspect middleware / Nginx response header config |
| `LOW` | Missing security event audit log on login failure, role change, export, API key creation, or deletion | Confirm append-only audit trail includes actor, tenant, action, target, IP, timestamp |
| `NIT` | Minor hardening comment or header ordering refinement | Non-blocking |

---

## 5. Required Verification Evidence

- [ ] `gitleaks detect` clean (zero leaked secrets).
- [ ] Dependency audit (`pnpm audit` / `composer audit`) triaged.
- [ ] Negative auth tests executed: unauthenticated (`401`), wrong role (`403`), cross-tenant ID (`403`/`404`).
- [ ] Input boundary tests executed: unexpected extra fields rejected/stripped, malformed IDs, oversized payloads.
- [ ] Any `BLOCKER` or `HIGH` finding triggers mandatory **BLOCK** until root-cause fix + regression test are verified.
