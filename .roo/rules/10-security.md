# Roo Code Security Contract

Ground in `.ai/security/owasp-top10.md`, `.ai/security/owasp-api-top10.md`, `.ai/security/owasp-asvs.md`, and `.ai/security/owasp-checklist.md`.

- Zero SQL/NoSQL/command/XSS/SSRF/template injection.
- Server-side authorization + tenant scope + object ownership check on every private read and mutation.
- Argon2id or bcrypt>=12 password hashing; `HttpOnly; Secure; SameSite` cookies on web; `SecureStore`/Keychain/Keystore on mobile.
- Raw-body HMAC-SHA256 webhook verification with timestamp window and deduplication.
- Never commit secrets or write them to logs; redact tokens/passwords/PII in Pino/PSR-3 structured logs.
- Never execute destructive MCP operations without explicit human approval.
