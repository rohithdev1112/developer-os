# Security Review Report: `<PROJECT_OR_PR_NAME>`

> **Review Date:** `YYYY-MM-DD`  
> **Reviewer:** `<REVIEWER_NAME>`  
> **Scope / Commit Range:** `<BASE_SHA>..<HEAD_SHA>` | `<MODULE_OR_SERVICE>`  
> **Baseline:** OWASP Top 10 (2021), OWASP API Security Top 10 (2023), OWASP ASVS L2  
> **Release Verdict:** `APPROVE` | `APPROVE WITH FOLLOW-UPS` | `BLOCK`

---

## 1. Executive Summary

- **Critical / Blocker findings:** `<COUNT>`
- **High findings:** `<COUNT>`
- **Medium / Low / Nit findings:** `<COUNT>`
- **Key Risk Summary:** Concise 2–3 sentence overview of overall security posture and release readiness.

---

## 2. Findings Table

| ID | Severity | Location (`file:line`) | Category (OWASP/CWE) | Issue Summary | Status |
|---|---|---|---|---|---|
| `SEC-01` | `BLOCKER` | `src/api/orders.ts:42` | API1:2023 BOLA / CWE-639 | Missing `tenant_id` ownership predicate on read/update | Open |
| `SEC-02` | `HIGH` | `src/lib/sql.ts:18` | A03:2021 Injection / CWE-89 | Dynamic query string interpolation | Open |

> **Severity Scale:** `BLOCKER` (active exploit/data breach risk — blocks merge) | `HIGH` (significant authz/injection/crypto flaw) | `MEDIUM` (defense-in-depth gap) | `LOW` (minor hardening) | `NIT` (style/clarity).

---

## 3. Detailed Findings

### `SEC-01` — `<Short Title>` (`BLOCKER`)
- **Location:** `<path/to/file.ext:line>`
- **Exploit / Failure Scenario:** Step-by-step description of how an attacker or unintended tenant can trigger the flaw.
- **Impact:** Confidentiality / Integrity / Availability / Financial / Compliance impact.
- **Remediation:** Exact code-level fix (parameterized query, server-side RBAC check, tenant predicate, header hardening).
- **Regression Test Required:** Automated test proving the exploit is closed.

---

## 4. Control Verification Matrix

| Control Area | Status | Notes / Evidence |
|---|---|---|
| Authentication (MFA, session/JWT rotation, Argon2id/bcrypt) | Pass / Fail / N/A | |
| Authorization (RBAC/ABAC + tenant scope + object ownership) | Pass / Fail / N/A | |
| Input validation & output encoding (Zod/DTOs, safe DOM) | Pass / Fail / N/A | |
| Injection prevention (bound params, safe shell/NoSQL) | Pass / Fail / N/A | |
| Secrets management (zero hardcoded creds, gitleaks clean) | Pass / Fail / N/A | |
| Rate limiting, idempotency, anti-replay (webhooks) | Pass / Fail / N/A | |
| Security headers (CSP, HSTS, CORS allowlist) | Pass / Fail / N/A | |
| Dependency audit (`pnpm audit` / `composer audit` / SCA) | Pass / Fail / N/A | |
| Structured logging & PII/secret redaction | Pass / Fail / N/A | |

---

## 5. Residual Risks & Follow-Ups

- Document any accepted risk with owner, compensating control, and expiry date (requires ADR/security sign-off).
