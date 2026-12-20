# Workflow: Security Audit & Hardening

> **Purpose:** Periodic or pre-launch structured security assessment aligned with OWASP Top 10, OWASP API Top 10 (2023), and ASVS Level 2.  
> **Owner:** [../agents/security.md](../agents/security.md) | **Rubric:** [../reviews/security-review.md](../reviews/security-review.md) | **Checklist:** [../security/owasp-checklist.md](../security/owasp-checklist.md).

---

## Entry Criteria

- [ ] Explicit scope boundary (repositories, APIs, environments, trust boundaries) and **written authorization** for any dynamic/DAST scan target (staging only; never unauthorized prod probing).
- [ ] Access to architecture diagrams, OpenAPI spec, lockfiles, IaC/CI configs, and prior open risk exceptions.

---

## Audit Phases

### Phase 1 — Automated Baseline Scans
1. **Secrets:** `gitleaks detect --config .gitleaks.toml --verbose` (check full git history when auditing existing repo).
2. **SCA / Supply Chain:** `pnpm audit --audit-level=high`, `composer audit`, inspect unpinned GitHub Actions/base images, review recent lockfile additions.
3. **SAST:** Semgrep / CodeQL OWASP rulesets against TypeScript, JS, PHP, and IaC/Dockerfiles.
4. **Container / Config:** Trivy image + config scan, `hadolint`, Nginx/TLS/header check.

### Phase 2 — Manual Adversarial Review (High-Risk Surfaces)
Automated tools miss logic flaws — manually inspect every item below:
1. **Authentication & Sessions:** Password hashing (Argon2id/bcrypt >= 12), MFA/OTP rate limiting, JWT algorithm/claims, cookie flags (`HttpOnly`, `Secure`, `SameSite`), session rotation/revocation, reset token TTL/entropy.
2. **Authorization & Multi-Tenancy (BOLA/BFLA):** Trace every route, Server Action, GraphQL resolver, export, and queue worker for missing RBAC/ABAC, missing `tenant_id` predicate, RLS bypass, or cache/S3 key collision.
3. **Input, Injection & Mass Assignment:** SQL/NoSQL raw builders, shell calls, HTML sinks, prototype pollution, unvalidated webhook payloads, file upload magic bytes/storage location, SSRF IP/redirect guards.
4. **Financial & Business Logic:** Client-trusted prices/discounts, negative quantities, floating-point money, race conditions on balances/coupons/credits, non-idempotent payment endpoints.
5. **Logging, Errors & Privacy:** Secret/PII leakage in logs, verbose error responses, missing audit log on privileged mutations, GDPR export/erasure gaps.

### Phase 3 — Dynamic Verification (Staging Only)
1. Execute negative auth & cross-tenant isolation test suite ([../testing/security-testing.md](../testing/security-testing.md)).
2. Run OpenAPI-driven OWASP ZAP baseline / Schemathesis fuzzing against isolated staging stack.
3. Verify security response headers (`CSP`, `HSTS`, `X-Content-Type-Options`, `Referrer-Policy`, `frame-ancestors`), CORS origin strictness, and TLS configuration.

### Phase 4 — Triage, Remediate & Verify Closure
| Severity | Remediation SLA | Gate |
|---|---|---|
| `CRITICAL` / `BLOCKER` | Immediate (24h containment / hotfix) | Stop release; rotate compromised creds immediately |
| `HIGH` | `<= 7 days` | Block production launch of affected feature |
| `MEDIUM` | `<= 30 days` | Tracked ticket with owner |
| `LOW` | `<= 90 days` | Backlog hardening |

Re-test every remediated finding with a permanent automated regression test.

---

## Verification Commands

```bash
pnpm run secrets:scan
pnpm audit --audit-level=high
composer audit
# Optional local SAST / container checks:
semgrep --config p/owasp-top-ten .
trivy fs --severity HIGH,CRITICAL .
```

---

## Exit Criteria

- [ ] Executive report delivered: posture (`PASS` | `PASS_WITH_RISK` | `BLOCK`), findings with CWE/OWASP ID + `file:line` + remediation, and residual risk waivers signed by human owner.
- [ ] Zero unresolved `CRITICAL`/`BLOCKER` findings and zero unrotated leaked secrets.
- [ ] Regression tests added for all patched vulnerabilities.
