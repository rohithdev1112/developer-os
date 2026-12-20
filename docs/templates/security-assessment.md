# Security Assessment & Threat Model: [Feature / Service Name]

- **Owner:** `[Feature Lead]`
- **AppSec Reviewer:** `[Security Owner]`
- **Status:** `[Draft | In Review | Approved | Approved with Conditions]`
- **Risk Rating:** `[Low | Medium | High | Critical]`
- **Scope / Links:** `[TDD | RFC | PR | Repo path]`
- **Date:** `[YYYY-MM-DD]`

---

## 1. Asset & Data Classification

| Data / Asset | Classification | Stored / Processed Where | Encryption / Retention |
|---|---|---|---|
| `[e.g., Customer PII / Email]` | `[Confidential]` | `[PostgreSQL / S3]` | `[AES-256-GCM at rest, TLS 1.3 in transit, GDPR erase]` |
| `[e.g., Payment Refs / Ledger]` | `[Restricted / Financial]` | `[PSP + billing schema]` | `[Tokenized PAN only (SAQ A), immutable 7y retention]` |
| `[e.g., OAuth Refresh Tokens]` | `[Secret]` | `[Encrypted column]` | `[KMS envelope encrypted, zero log exposure]` |

## 2. Trust Boundaries & Data Flow

Describe every trust boundary crossed (anonymous internet → WAF → API, authenticated tenant user → multi-tenant DB, third-party webhook → queue worker, internal admin → support tool, AI/MCP → external untrusted text). Link or embed C4/Mermaid diagram.

## 3. STRIDE Threat Analysis & Controls

| Threat | Category | Affected Boundary | Likelihood / Impact | Mitigation / Control | Verified By |
|---|---|---|---|---|---|
| Cross-tenant read/write via guessed UUID | Information Disclosure / Tampering | API → DB | Med / Critical | Authz policy + PG `FORCE RLS` + composite FKs | Negative integration test |
| Privilege escalation / mass assignment | Elevation of Privilege | `PATCH` DTO | Med / High | Strict Zod `.strict()` + server-derived role/tenant | Contract test |
| Forged or replayed payment webhook | Spoofing / Repudiation | PSP → Webhook | Med / Critical | Raw-body HMAC `timingSafeEqual` + 5-min window + unique event table | Replay test |
| SSRF via user-supplied webhook URL | Tampering / Info Disc | Worker → Internet | Med / High | DNS resolve + block RFC1918/169.254/loopback + no redirects | Unit/integration test |
| Brute force / enumeration on auth | Spoofing / DoS | Edge → Auth | High / High | Rate limits + Argon2id + MFA + generic responses | Load/sec test |
| Prompt injection via untrusted tool output | Tampering / Info Disc | External data → AI/MCP | Med / High | Treat data untrusted + read-only MCP roles + human approval gate | Policy review |

## 4. OWASP ASVS L2 Gate Summary

- [ ] Authentication & session hygiene verified (`HttpOnly`/`Secure`/`SameSite`, SecureStore on mobile, MFA for admins).
- [ ] Authorization & tenant isolation enforced server-side on every read/mutation/job.
- [ ] Input validation, parameterized queries, safe output encoding, and CSP enforced.
- [ ] Secrets stored outside VCS; `gitleaks` clean; dependencies audited.
- [ ] Security audit logs capture sensitive actions with PII/secrets redacted.

## 5. Residual Risks & Conditions

| ID | Risk Description | Severity | Compensating Control | Owner | Expiration / Revisit |
|---|---|---|---|---|---|
| `RR-1` | `[Accepted gap, if any]` | `[Low/Med]` | `[Control]` | `[Name]` | `[YYYY-MM-DD]` |

## 6. Sign-Off

- **Feature Owner:** `[Name / Date]`
- **Security Reviewer:** `[Name / Date]`
- **Checklist reference:** [`checklists/security-audit.md`](../../checklists/security-audit.md) · [`checklists/owasp-asvs.md`](../../checklists/owasp-asvs.md)
