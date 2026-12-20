## Security Change Summary

> **Warning:** Do NOT paste live credentials, exploit payloads for unpatched systems, or private customer PII in this PR description.

- **Advisory / CVE / GHSA:** `N/A`
- **Internal Security Ticket:** `#`
- **Severity (CVSS / Internal):** `Critical / High / Medium / Low`
- **OWASP Category:** `e.g., A01 Broken Access Control / API1 BOLA`

## Threat & Remediation

- **Vulnerability / Risk:** 
- **Attack Vector / Exploit Scenario:** 
- **Remediation Implemented:** 
- **Defense-in-Depth Controls Added:** 

## Security Control Verification

- [ ] Server-side RBAC/ABAC + tenant scope + object ownership checked (no BOLA/IDOR)
- [ ] Input validation & output encoding enforced at trust boundaries
- [ ] Parameterized queries / safe shell / safe DOM APIs only
- [ ] Secrets stored in vault/env only; secret scan (`gitleaks`) passed
- [ ] Cryptographic primitives comply with policy (Argon2id / bcrypt >= 12, CSPRNG, TLS)
- [ ] Dependency vulnerability scan / SBOM updated (`automerge` disabled)
- [ ] Structured logs redact tokens, credentials, session IDs, and PII
- [ ] Regression security test added (negative test proving exploit is blocked)

## Compatibility & Disclosure

- [ ] Breaking changes or token/session invalidation impacts documented
- [ ] Coordinated disclosure / customer advisory timeline confirmed with `@org/security-team`
- [ ] Audit log / compliance evidence captured (if applicable)

## Verification Evidence

<!-- Provide exact commands and redacted output summaries. -->

- [ ] SAST / secret scan:
- [ ] Dependency audit:
- [ ] Security regression tests:
- [ ] Build & full CI checks:

## Required Approvals

- [ ] `@org/security-team` review requested
- [ ] Domain / service owner review requested
