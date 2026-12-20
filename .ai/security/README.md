# Security Standards & AppSec Specification Hub

> **Authority:** Canonical security knowledge base for Developer OS.  
> **Target Baseline:** OWASP ASVS Level 2 (Standard), OWASP Top 10:2021, OWASP API Security Top 10:2023, NIST SP 800-63B, RFC 9457, PCI DSS v4.0.1 (for payment flows).  
> **Rule:** If a security control conflicts with convenience, delivery speed, or developer preference, **security always wins**.

---

## 1. Security Architecture Principles

Every system built or reviewed under Developer OS must enforce these invariants across all layers:

1. **Deny by default.** Every route, GraphQL resolver, RPC method, storage object, queue consumer, and database row denies access unless explicitly permitted by policy.
2. **Server-side enforcement at every trust boundary.** Never trust client-supplied `userId`, `tenantId`, `role`, `permissions`, `price`, `tax`, `discount`, `status`, or computed totals.
3. **Defense in depth.** Layer controls: network/WAF → rate limiting → authentication → authorization (RBAC/ABAC + ownership) → input schema validation → parameterized data access → database constraints/RLS → output encoding → security headers → audit logging.
4. **Least privilege.** Services, DB roles, IAM policies, API keys, MCP servers, and CI tokens receive only the minimum permissions required for their exact scope.
5. **Fail closed.** When an auth service, policy evaluator, signature check, or rate-limiter dependency fails, reject the request with an appropriate `4xx`/`5xx` error rather than granting access.
6. **Secure cryptographic defaults.** Use vetted standards (Argon2id, AES-256-GCM, Ed25519/ES256/RS256, HKDF-SHA256, HMAC-SHA256, CSPRNG). Never invent cryptography.
7. **Zero secrets in code or logs.** All credentials live in a vault/secret manager injected at runtime; all logs redact secrets, tokens, cookies, and PII.

---

## 2. Document Index (27 Specifications)

### Frameworks & Checklists
| File | Scope |
|---|---|
| [owasp-top10.md](./owasp-top10.md) | OWASP Top 10:2021 threat vectors, hardened patterns, negative tests |
| [owasp-api-top10.md](./owasp-api-top10.md) | OWASP API Security Top 10:2023 (BOLA, BOPLA, SSRF, Resource Consumption) |
| [owasp-asvs.md](./owasp-asvs.md) | OWASP ASVS Level 2 control matrix across V1–V14 |
| [owasp-checklist.md](./owasp-checklist.md) | Pre-merge and pre-release OWASP verification gate |
| [checklist.md](./checklist.md) | Operational AppSec review checklist for PRs, services, and deployments |

### Identity, Access & Session Security
| File | Scope |
|---|---|
| [authentication.md](./authentication.md) | AuthN architecture, MFA/WebAuthn/TOTP, brute-force & enumeration defenses |
| [authorization-rbac-abac.md](./authorization-rbac-abac.md) | Server-side RBAC/ABAC, ownership checks, BOLA/BFLA prevention |
| [jwt.md](./jwt.md) | Ed25519/ES256/RS256 signing, algorithm pinning, claims, rotation, revocation |
| [sessions.md](./sessions.md) | Opaque server-side sessions, cookies, rotation, idle/absolute timeouts |
| [passwords.md](./passwords.md) | Argon2id/bcrypt parameters, breach checks, reset flows, NIST 800-63B |
| [multi-tenant-isolation.md](./multi-tenant-isolation.md) | PostgreSQL RLS, tenant-scoped caches/storage/queues, cross-tenant testing |

### Injection, Web & Network Defenses
| File | Scope |
|---|---|
| [api-security.md](./api-security.md) | REST/GraphQL/RPC hardening, schema validation, pagination, idempotency, RFC 9457 |
| [csrf.md](./csrf.md) | SameSite cookies, Fetch Metadata, Origin/Referer checks, synchronizer tokens |
| [xss.md](./xss.md) | Context-aware encoding, DOMPurify, CSP Level 3 nonces, React/Next.js/Blade safety |
| [sql-injection.md](./sql-injection.md) | Parameterized queries, ORM traps, dynamic identifiers allowlists, PG/MySQL |
| [nosql-injection.md](./nosql-injection.md) | MongoDB operator injection, `$where` bans, schema validation, type coercion |
| [ssrf.md](./ssrf.md) | Egress allowlists, DNS rebinding protection, IPv4/IPv6/cloud metadata blocking |
| [headers.md](./headers.md) | Strict HSTS, CSP, COOP/COEP/CORP, CORS, Permissions-Policy values |
| [uploads.md](./uploads.md) | Magic-byte validation, re-encoding, object storage isolation, AV scanning |
| [rate-limiting.md](./rate-limiting.md) | Token bucket/sliding window, IP+principal keys, cost-based GraphQL/API limits |

### Data Protection, Platform & High-Risk Domains
| File | Scope |
|---|---|
| [secrets.md](./secrets.md) | Vaults, rotation, `.gitleaks.toml`, env validation, incident revocation |
| [cryptography.md](./cryptography.md) | AES-256-GCM, envelope encryption, Ed25519, HMAC, CSPRNG, key lifecycle |
| [logging.md](./logging.md) | Structured audit logs, PII/secret redaction, tamper-evidence, alerting |
| [supply-chain.md](./supply-chain.md) | Lockfile integrity, SBOM, SLSA provenance, dependency pinning, CI hardening |
| [webhook-security.md](./webhook-security.md) | HMAC-SHA256 raw-body verification, timestamp tolerance, replay & SSRF defense |
| [payment-pci.md](./payment-pci.md) | PCI DSS v4.0.1 scope reduction, tokenization, integer money, double-entry ledger |

---

## 3. Severity Classification Standard

Use these exact severities during security reviews and threat models:

| Severity | Definition | SLA / Merge Policy |
|---|---|---|
| **BLOCKER / CRITICAL** | Exploitable RCE, SQLi, auth bypass, cross-tenant data leak, exposed prod secret, payment tampering | Block merge & deploy immediately; rotate compromised credentials |
| **HIGH** | BOLA/IDOR on private resources, stored XSS, SSRF to internal network, weak password hashing, missing webhook sig verification | Block merge; fix and add regression test before release |
| **MEDIUM** | Missing security header, weak rate limiting, overly verbose error metadata, missing CSRF on low-impact mutation | Fix within current sprint; document compensating control if deferred |
| **LOW** | Hardening gap requiring unlikely preconditions (e.g., missing `Permissions-Policy` directive, minor info leak) | Track in backlog with owner and target milestone |
| **NIT / INFO** | Defense-in-depth improvement or documentation clarification | Optional; do not block merge |

---

## 4. Minimum Context Loading by Task

- **Auth / Sessions / SSO:** `authentication.md`, `authorization-rbac-abac.md`, `sessions.md`, `jwt.md`, `passwords.md`, `rate-limiting.md`
- **Public API / BFF:** `api-security.md`, `owasp-api-top10.md`, `headers.md`, `csrf.md`, `rate-limiting.md`, `logging.md`
- **Database / Multi-tenant SaaS:** `sql-injection.md` or `nosql-injection.md`, `multi-tenant-isolation.md`, `cryptography.md`
- **Billing / Checkout / Webhooks:** `payment-pci.md`, `webhook-security.md`, `cryptography.md`, `logging.md`, `api-security.md`
- **File Uploads / Outbound Fetch:** `uploads.md`, `ssrf.md`, `headers.md`
- **Pre-Release Audit:** `owasp-checklist.md`, `checklist.md`, `owasp-asvs.md`, `supply-chain.md`, `secrets.md`

---

## 5. Audit Gate Before Marking Work Complete

- [ ] Every external input validated with strict runtime schema (unknown keys rejected or stripped).
- [ ] Every private read and mutation enforces server-side authN, authZ, ownership, and tenant scope.
- [ ] No dynamic SQL/NoSQL/shell/template concatenation from untrusted input.
- [ ] Secrets pass `.gitleaks.toml` with zero hardcoded keys, tokens, or DB credentials.
- [ ] Security headers and CORS policies match `headers.md`.
- [ ] Negative security tests cover unauthorized, cross-tenant, malformed, and replay cases.
- [ ] Logs capture security events without leaking tokens, passwords, PANs, or PII.
