# Windsurf Security Rules

Canonical specs: `.ai/security/README.md`, `.ai/security/owasp-top10.md`, `.ai/security/owasp-api-top10.md`, `.ai/security/owasp-asvs.md`.

- **Queries:** Parameterized SQL / bound PDO (`EMULATE_PREPARES => false`) / strict Zod-validated Mongo filters. Zero dynamic string interpolation or client operator injection.
- **Auth & Sessions:** Argon2id/bcrypt>=12 passwords. `HttpOnly; Secure; SameSite` cookies (web) and `SecureStore`/Keychain/Keystore (mobile). Never `localStorage` or `AsyncStorage` for tokens.
- **Authorization:** Server-side RBAC/ABAC + tenant isolation (`FORCE RLS` / composite `(tenant_id, id)` FKs) + ownership checks on every private read/mutation.
- **Defenses:** Nonce CSP, exact-origin CORS, CSRF protection, SSRF IP-pinned fetch, magic-byte upload validation, fail-closed auth rate limits, raw-body HMAC webhook verification with timestamp window and dedupe.
- **Errors & Logs:** RFC 9457 error responses without stack traces or SQL leaks. Structured JSON logs with secrets/PII redacted.
