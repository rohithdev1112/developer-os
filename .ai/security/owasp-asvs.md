# OWASP ASVS Level 2 — Control Matrix

> **Standard:** OWASP Application Security Verification Standard (ASVS) v4.0.3 **Level 2 (Standard)**.  
> **Applicability:** Mandatory baseline for all production web apps, SaaS platforms, B2B CRM/ERP systems, and APIs handling sensitive customer or business data. Financial/healthcare/high-risk flows add ASVS L3 hardening where noted.

---

## Verification Levels Summary

- **L1 (Opportunistic):** Bare minimum against automated/low-effort attacks. Insufficient for Developer OS production apps.
- **L2 (Standard — Developer OS Default):** Protects sensitive B2B/B2C data, PII, multi-tenant records, and authenticated business logic.
- **L3 (Advanced):** High-value targets (banking, core ledger, SSO/IdP, medical, defense) — adds hardware-backed keys, strict egress isolation, continuous tamper-evident auditing, and independent pentesting.

---

## V1: Architecture, Design and Threat Modeling

| Control | Requirement | Status Criteria |
|---|---|---|
| V1.1.2 | Threat model maintained for every significant feature/epic | Documented trust boundaries, assets, abuse cases, mitigations |
| V1.1.4 | All components separated by trust boundary (web, API, worker, DB) | No direct DB access from browser/client or untrusted scripts |
| V1.2.1 | Unique, least-privilege OS/DB/cloud service accounts | App DB role lacks `SUPERUSER`, `DROP TABLE`, DDL rights |
| V1.4.1 | Trusted server-side enforcement of access control | Zero client-only permission gates |
| V1.14.2 | Security headers and TLS centrally enforced at gateway/middleware | Verified via automated integration tests |

---

## V2: Authentication

| Control | Requirement | Deep-Dive |
|---|---|---|
| V2.1.1 | Minimum 12-char password (15+ if single-factor), max ≥ 128 chars | [passwords.md](./passwords.md) |
| V2.1.7 | Check new/changed passwords against breached-password corpus (k-anonymity HIBP) | [passwords.md](./passwords.md) |
| V2.1.9 | No arbitrary composition rules (allow spaces & Unicode; normalize NFC/NFKC) | [passwords.md](./passwords.md) |
| V2.2.1 | Anti-automation / rate-limiting / progressive backoff on login & reset | [rate-limiting.md](./rate-limiting.md) |
| V2.2.2 | Uniform error messages and timing on credential/reset/lookup flows | [authentication.md](./authentication.md) |
| V2.4.1 | Argon2id (preferred) or bcrypt (cost ≥ 12) for stored credentials | [passwords.md](./passwords.md) |
| V2.5.4 | Single-use, time-bounded (≤ 15–30 min), CSPRNG reset tokens stored hashed | [passwords.md](./passwords.md) |
| V2.8.1 | MFA supported for all users; mandatory for admins & privileged billing roles | [authentication.md](./authentication.md) |
| V2.9.2 | CSPRNG-generated OTP secrets, rate-limited attempts, replay-blocked TOTP | [authentication.md](./authentication.md) |

---

## V3: Session Management

| Control | Requirement | Deep-Dive |
|---|---|---|
| V3.1.1 | Session tokens never appear in URLs, query strings, or logs | [sessions.md](./sessions.md) |
| V3.2.1 | New session token issued after authN, MFA step-up, and privilege elevation | [sessions.md](./sessions.md) |
| V3.2.2 | ≥ 128 bits of CSPRNG entropy in opaque session identifiers | [sessions.md](./sessions.md) |
| V3.3.1 | Complete server-side session invalidation on logout | [sessions.md](./sessions.md) |
| V3.3.2 | Idle timeout (15–30 min privileged, 24h standard) & absolute timeout enforced | [sessions.md](./sessions.md) |
| V3.4.1–5 | Cookie attributes: `Secure`, `HttpOnly`, `SameSite=Lax` or `Strict`, `__Host-` prefix | [sessions.md](./sessions.md) |
| V3.5.2 | Refresh tokens rotated on every use with reuse detection revoking token family | [jwt.md](./jwt.md) |

---

## V4: Access Control

| Control | Requirement | Deep-Dive |
|---|---|---|
| V4.1.1 | Access control enforced strictly on trusted server layer | [authorization-rbac-abac.md](./authorization-rbac-abac.md) |
| V4.1.3 | Principle of least privilege; default-deny for every route and action | [authorization-rbac-abac.md](./authorization-rbac-abac.md) |
| V4.2.1 | Object-level checks prevent horizontal/cross-tenant access (BOLA/IDOR) | [multi-tenant-isolation.md](./multi-tenant-isolation.md) |
| V4.2.2 | Anti-CSRF controls on all cookie-authenticated state-changing requests | [csrf.md](./csrf.md) |
| V4.3.1 | Admin interfaces segregated and protected by MFA + strict RBAC | [authorization-rbac-abac.md](./authorization-rbac-abac.md) |

---

## V5: Validation, Sanitization and Encoding

| Control | Requirement | Deep-Dive |
|---|---|---|
| V5.1.1 | Protect against HTTP parameter pollution and duplicate keys | [api-security.md](./api-security.md) |
| V5.1.3 | Positive allowlist schema validation for all external inputs | [api-security.md](./api-security.md) |
| V5.2.1 | Sanitize untrusted HTML with vetted library (DOMPurify) before rendering | [xss.md](./xss.md) |
| V5.2.6 | SSRF defense with allowlists, DNS validation, metadata IP blocking | [ssrf.md](./ssrf.md) |
| V5.3.4 | Parameterized queries / bound statements only — zero string concatenation | [sql-injection.md](./sql-injection.md) |
| V5.3.8 | Prevent OS command injection; avoid shell invocation entirely | [owasp-top10.md](./owasp-top10.md) |

---

## V6: Stored Cryptography

| Control | Requirement | Deep-Dive |
|---|---|---|
| V6.2.1 | FIPS/NIST-vetted algorithms (AES-256-GCM, Ed25519, ES256, SHA-256/512) | [cryptography.md](./cryptography.md) |
| V6.2.5 | Unique, non-repeating nonces/IVs generated via CSPRNG per encryption | [cryptography.md](./cryptography.md) |
| V6.3.1 | All tokens, nonces, salts, and IDs use OS CSPRNG (`crypto.randomBytes`, `random_bytes`) | [cryptography.md](./cryptography.md) |
| V6.4.1 | Key management via Vault/KMS with documented rotation schedule | [secrets.md](./secrets.md) |

---

## V7: Error Handling and Logging

| Control | Requirement | Deep-Dive |
|---|---|---|
| V7.1.1 | Zero passwords, tokens, session IDs, keys, or PANs in logs | [logging.md](./logging.md) |
| V7.2.1 | Log authN, authZ denials, admin actions, input tampering with correlation IDs | [logging.md](./logging.md) |
| V7.3.1 | Logs encode/sanitize untrusted values to prevent CRLF log injection | [logging.md](./logging.md) |
| V7.4.1 | Generic error payloads (RFC 9457) with no stack traces or internal details | [api-security.md](./api-security.md) |

---

## V8: Data Protection

| Control | Requirement |
|---|---|
| V8.1.1 | Identify and classify sensitive data (PII, PCI, credentials, tenant secrets) in schema docs |
| V8.2.1 | Explicit `Cache-Control: no-store` on sensitive responses; never cache private data publicly |
| V8.3.4 | Field-level encryption or tokenization for highest-risk columns (SSN, tax IDs, API tokens) |
| V8.3.6 | Enforce data retention and secure deletion/anonymization workflows (GDPR/CCPA) |

---

## V9: Communications

| Control | Requirement |
|---|---|
| V9.1.1 | TLS 1.2+ (prefer 1.3) for all external and internal service-to-service traffic |
| V9.1.2 | Disable legacy ciphers, SSLv3, TLS 1.0/1.1, and TLS compression |
| V9.2.1 | mTLS or authenticated private networking between backend microservices and DBs |

---

## V10: Malicious Code & Supply Chain

- **V10.2.1:** Third-party code/packages verified via pinned lockfiles, checksums, and SCA scans.
- **V10.3.2:** SRI hashes or self-hosting for external browser assets. See [supply-chain.md](./supply-chain.md).

---

## V11: Business Logic

- **V11.1.1:** Only documented sequential workflow transitions allowed (finite state machines).
- **V11.1.4:** Anti-automation, quotas, and idempotency keys guard sensitive business actions.
- **V11.1.8:** Atomic DB transactions prevent race conditions / TOCTOU (double spend, negative inventory).

---

## V12: Files and Resources

- **V12.1.1:** File size and count limits enforced before buffering into memory.
- **V12.2.1:** Validate file type by magic bytes + allowlist, never client `Content-Type` or extension alone.
- **V12.3.1:** Never use user input directly in filesystem paths; store blobs outside web root in object storage with generated UUID keys.
- **V12.4.1:** Serve untrusted user files from a separate cookieless origin with `Content-Disposition: attachment` and `X-Content-Type-Options: nosniff`. See [uploads.md](./uploads.md).

---

## V13: API and Web Service

- **V13.1.1:** Enforce consistent authN/authZ/validation across REST, GraphQL, WebSocket, and RPC handlers.
- **V13.2.1:** Restrict allowed HTTP methods per endpoint (`405 Method Not Allowed` with `Allow` header).
- **V13.2.3:** Require `Content-Type` verification and schema validation on every mutating payload.

---

## V14: Configuration

- **V14.1.1:** Reproducible IaC / container builds with pinned digests and non-root execution.
- **V14.2.1:** Keep frameworks, runtimes, and base images patched within SLA (critical 48h, high 7d).
- **V14.4.1–7:** Strict response headers (`CSP`, `HSTS`, `X-Content-Type-Options`, `Referrer-Policy`, `Frame-Ancestors`). See [headers.md](./headers.md).

---

## Audit Sign-Off Gate

- [ ] All applicable V1–V14 Level 2 rows mapped to automated tests or verified infrastructure controls.
- [ ] Exceptions approved in writing by AppSec/Tech Lead with compensating control and expiry date.
- [ ] Evidence archived per release (SAST, DAST, SCA, SBOM, secret scan, pentest report where applicable).
