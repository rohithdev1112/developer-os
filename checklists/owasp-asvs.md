# OWASP ASVS Level 2 Verification Checklist

Compact operational verification tracker covering the **OWASP Application Security Verification Standard (ASVS) Level 2** baseline mandated by [ADR-0002](../architecture/adr/0002-security-by-default-baseline.md).

---

## V1: Architecture, Design & Threat Modeling `[HIGH]`
- [ ] Documented C4 Context/Container diagrams and trust boundaries exist for the system.
- [ ] High-risk features (auth, billing, multi-tenancy, uploads) have a reviewed [Security Assessment](../docs/templates/security-assessment.md).
- [ ] All security controls execute server-side in shared centralized middleware/policies (no scattered ad-hoc checks).

## V2: Authentication `[BLOCKER]`
- [ ] Minimum password length `>= 12` chars; breached password check active; no forced arbitrary complexity/rotation rules.
- [ ] Passwords hashed via Argon2id (or bcrypt cost >= 12) with per-password random salt.
- [ ] Anti-automation/rate limiting on login, signup, reset, and OTP verification.
- [ ] MFA (WebAuthn/passkey or TOTP) enforced for admins and supported for all tenant accounts.
- [ ] Recovery/reset tokens are single-use, CSPRNG, hashed at rest, expire `<= 30 min`, and invalidate active sessions on password change.

## V3: Session Management `[BLOCKER]`
- [ ] Session tokens hold `>= 128` bits of CSPRNG entropy and are invalidated server-side on logout/revocation.
- [ ] Session cookie flags set: `HttpOnly`, `Secure`, `SameSite=Lax` (or `Strict`), explicit short idle & absolute timeouts.
- [ ] New session ID issued upon login and any privilege change (prevents session fixation).
- [ ] State-changing cookie-authenticated endpoints enforce CSRF token or strict Origin/Fetch Metadata verification.

## V4: Access Control `[BLOCKER]`
- [ ] Deny-by-default policy enforced on every endpoint, field, export, and background job.
- [ ] Object-level (BOLA) and property-level (mass assignment / field leak) authorization checked server-side.
- [ ] Multi-tenant isolation backed by DB RLS + tenant-scoped keys/paths/queues.
- [ ] Administrative endpoints isolated, MFA-protected, rate-limited, and fully audited.

## V5: Validation, Sanitization & Encoding `[BLOCKER]`
- [ ] Strict positive allowlist schema validation on all external inputs (`body`, `query`, `params`, headers, files, webhooks).
- [ ] Context-aware output encoding prevents reflected, stored, and DOM XSS; zero unsanitized HTML sinks.
- [ ] Parameterized SQL/prepared statements and safe ORM APIs prevent SQL/NoSQL/LDAP/OS injection.
- [ ] Untrusted URLs validated against scheme & resolved IP allow/block rules (SSRF defense).

## V6–V9: Cryptography & Communications `[BLOCKER]`
- [ ] Modern vetted algorithms only (AES-256-GCM, SHA-256/HMAC-SHA-256, Ed25519/ECDSA P-256, Argon2id). Zero MD5/SHA1/DES/ECB.
- [ ] TLS 1.2/1.3 everywhere (external + internal sensitive hops); HSTS enabled; invalid certs never ignored.
- [ ] Cryptographic keys stored in KMS/vault with documented rotation schedule and separated from ciphertext.

## V10–V12: Logging, API, Files & Error Handling `[HIGH]`
- [ ] Global error handler returns generic RFC 9457 errors without stack traces or internal details.
- [ ] Audit logs record auth, authz denials, privilege changes, exports, and financial posts with redaction and tamper protection.
- [ ] File uploads validate MIME/magic bytes, enforce size limits, generate random names, isolate storage, and scan malware.
- [ ] HTTP security headers verified (`CSP`, `X-Content-Type-Options: nosniff`, `Referrer-Policy`, `Permissions-Policy`, `frame-ancestors`).

## V13–V14: Build, Config & Supply Chain `[BLOCKER]`
- [ ] Production builds ship zero debug modes, dev routes, test fixtures, sample credentials, or source-map secret leaks.
- [ ] Reproducible lockfile installs, automated vulnerability/SBOM/image scanning (`audit`, CodeQL, Trivy), and `gitleaks` in CI.
- [ ] Containers run non-root with read-only root FS and dropped capabilities.
