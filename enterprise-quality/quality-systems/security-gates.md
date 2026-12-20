# Security Gates

> **Type:** Mandatory Security Gate Specification (Zero-Exception Policy)  
> **Base Contract:** [AGENTS.md](../../AGENTS.md) · [owasp-top10.md](../../.ai/security/owasp-top10.md) · [owasp-api-top10.md](../../.ai/security/owasp-api-top10.md) · [owasp-asvs.md](../../.ai/security/owasp-asvs.md)  
> **Companions:** [security-audit.md](../../checklists/security-audit.md) · [owasp-asvs.md (checklist)](../../checklists/owasp-asvs.md) · [owasp-checklist.md](../../.ai/security/owasp-checklist.md) · [security-baseline.md](../../docs/security-baseline.md) · [security-review.md](../../.ai/reviews/security-review.md)  
> **Automation:** [check-secrets.ps1](../../scripts/check-secrets.ps1) · [security-scan.ps1](../../automation/scripts/security-scan.ps1) · [security-scan.sh](../../automation/scripts/security-scan.sh) · [audit-deps.ps1](../../automation/scripts/audit-deps.ps1)

---

## 1. Security Gate Matrix

| Gate ID | Stage | Control Surface | Blocking Threshold | Scanner / Owner |
|---|---|---|---|---|
| `SEC-G1` | Pre-Commit | Secrets, keys, `.env` files | 0 detected secrets / credentials | [check-secrets.ps1](../../scripts/check-secrets.ps1) / author |
| `SEC-G2` | PR CI | SAST, SCA, IaC, secret history | 0 Critical / 0 High with available fix | [security-scan.ps1](../../automation/scripts/security-scan.ps1), [audit-deps.ps1](../../automation/scripts/audit-deps.ps1) |
| `SEC-G3` | PR Review | AuthN/AuthZ, tenant isolation, input/output, crypto | 0 unverified trust boundaries; ASVS L2 met | Code owner + Security reviewer |
| `SEC-G4` | Container & Release | Image scan, SBOM, TLS/headers, signing keys | 0 Critical/High CVEs; certs valid >= 30 days | DevSecOps / Release manager |
| `SEC-G5` | Pre-Prod / Runtime | DAST / authz negative tests, WAF, audit logs | 0 BOLA/IDOR, injection, SSRF, or XSS findings | QA Security / SRE |

---

## 2. Vulnerability Remediation SLA Matrix

| Severity | CVSS v3.1 / Impact | CI / Release Action | Containment SLA | Fix SLA | Verification |
|---|---|---|---|---|---|
| **Critical** | `9.0–10.0` or active RCE / cross-tenant leak / secret exposure | **HARD BLOCK** / rollback | `< 1h` | `< 24h` | Security re-test + regression test |
| **High** | `7.0–8.9` or BOLA/SQLi/XSS/auth bypass | **HARD BLOCK** | `< 4h` | `< 7 days` | Security reviewer sign-off |
| **Medium** | `4.0–6.9` or defense-in-depth gap | Conditional pass w/ ticket | `< 24h` | `< 30 days` | Next release verification |
| **Low** | `0.1–3.9` or hardening recommendation | Non-blocking | Backlog triage | `< 90 days` | Periodic audit |

---

## 3. Pass / Conditional / Block Criteria

| Disposition | Criteria |
|---|---|
| **PASS** | Zero Critical/High findings across SAST, SCA, secret scan, container scan; all `[BLOCKER]` trust-boundary controls verified; ASVS L2 satisfied |
| **CONDITIONAL** | Medium/Low findings only, OR upstream High CVE with zero upstream patch + documented compensating control + CISO/Security Lead waiver `<= 14 days` |
| **BLOCK** | Any exposed secret, Critical/High fixable CVE, missing server-side authz, cross-tenant leak path, weak crypto/hash, raw query interpolation, or unvalidated upload/webhook |

---

## 4. Operational Security Gate Checklist

### Secrets & Supply Chain `[BLOCKER]`

- [ ] Secret scan clean on staged diff and full git history via [check-secrets.ps1](../../scripts/check-secrets.ps1); zero `.env`, private keys, tokens, or connection strings committed per [secrets.md](../../.ai/security/secrets.md).
- [ ] Compromised/rotated secrets immediately invalidated at provider level (not merely deleted from git).
- [ ] Dependency audit clean via [audit-deps.ps1](../../automation/scripts/audit-deps.ps1) / [audit-deps.sh](../../automation/scripts/audit-deps.sh); lockfile committed and verified per [supply-chain.md](../../.ai/security/supply-chain.md).
- [ ] SAST, container image scan, and SBOM generated cleanly via [security-scan.ps1](../../automation/scripts/security-scan.ps1).
- [ ] Signing keys, TLS certificates, JWT keys, and webhook secrets expire `> 30 days` from release date.

### Authentication, Sessions & Authorization `[BLOCKER]`

- [ ] Passwords hashed with Argon2id (preferred) or bcrypt (`cost >= 12`); zero MD5/SHA1/SHA256 per [passwords.md](../../.ai/security/passwords.md).
- [ ] Session/JWT controls enforce expiration, rotation, secure flags (`HttpOnly`, `Secure`, `SameSite`), and revocation per [sessions.md](../../.ai/security/sessions.md) and [jwt.md](../../.ai/security/jwt.md).
- [ ] No JWTs or session tokens stored in `localStorage` or unencrypted mobile `AsyncStorage`.
- [ ] Server-side RBAC/ABAC + object ownership enforced on every mutation and private read per [authorization-rbac-abac.md](../../.ai/security/authorization-rbac-abac.md).
- [ ] Multi-tenant scope enforced on every DB query, RLS policy, cache key, storage path, and queue payload per [multi-tenant-isolation.md](../../.ai/security/multi-tenant-isolation.md).
- [ ] Negative cross-tenant isolation test verified in CI (`Tenant A` denied access to `Tenant B` resources).

### Input Validation, Injection & Output Safety `[BLOCKER]`

- [ ] All external inputs (body, query, params, headers, webhooks, queues, files) validated with explicit strict schemas.
- [ ] Parameterized queries / bound statements used everywhere; zero string interpolation per [sql-injection.md](../../.ai/security/sql-injection.md) and [nosql-injection.md](../../.ai/security/nosql-injection.md).
- [ ] Output encoding enforced; zero untrusted input passed to `dangerouslySetInnerHTML`, `innerHTML`, `eval`, or shell calls per [xss.md](../../.ai/security/xss.md).
- [ ] SSRF egress allowlists and private-IP blocks enforced on server-side outbound fetches per [ssrf.md](../../.ai/security/ssrf.md).
- [ ] CSRF protection enabled on cookie-authenticated mutations per [csrf.md](../../.ai/security/csrf.md).
- [ ] File uploads validate magic bytes, size limits, extension allowlist, isolated storage bucket, and non-executable serving per [uploads.md](../../.ai/security/uploads.md).
- [ ] Webhook signature verification, timestamp replay window, and idempotent handling enforced per [webhook-security.md](../../.ai/security/webhook-security.md).

### Transport, Headers, Financial & Logging `[HIGH]`

- [ ] Security headers (`CSP`, `HSTS`, `X-Content-Type-Options`, `Referrer-Policy`, `Permissions-Policy`, frame-ancestors) configured per [headers.md](../../.ai/security/headers.md).
- [ ] Rate limiting and abuse protection applied to auth, password reset, OTP, webhook, and expensive endpoints per [rate-limiting.md](../../.ai/security/rate-limiting.md).
- [ ] Financial/billing/PCI boundaries verified against [payment-pci.md](../../.ai/security/payment-pci.md) and [billing-pci-tax.md](../../checklists/billing-pci-tax.md).
- [ ] Cryptographic primitives use vetted standard libraries; zero custom crypto or hardcoded IVs/salts per [cryptography.md](../../.ai/security/cryptography.md).
- [ ] Structured security audit logs capture auth events, privilege changes, and denials with zero PII, tokens, or passwords logged per [logging.md](../../.ai/security/logging.md).
- [ ] Error responses follow RFC 9457 with zero stack traces, internal SQL, or secret leakage.
- [ ] MCP / AI tool permissions adhere to least privilege per [security-standards.md](../../ai-ecosystem/mcp/security-standards.md).

### Security Documentation & Governance `[STANDARD]`

- [ ] Threat model updated for new trust boundaries using [threat-model-template.md](../../templates/security/threat-model-template.md) and [security-assessment.md](../../docs/templates/security-assessment.md).
- [ ] Dependency update automation active ([renovate.json](../../renovate.json) / [dependabot.yml](../../.github/dependabot.yml)).
- [ ] Incident response contacts and secret rotation procedure linked in runbook.

---

## 5. Gate Evidence Record

| Field | Required Value |
|---|---|
| Target Commit / Image Digest | Exact SHA + `@sha256:...` |
| Scan Reports Attached | Secret scan, SAST, SCA, container scan, DAST (if applicable) |
| Open Critical / High Count | Must be `0 / 0` (or approved compensating control for unpatched upstream) |
| Security Reviewer Sign-Off | Name, role, UTC timestamp |
| Disposition | `PASS` / `CONDITIONAL` / `BLOCK` |
