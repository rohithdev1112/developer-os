# ADR-0002: Security-by-Default Baseline (OWASP Top 10 / API Top 10 / ASVS L2)

- **Status:** Accepted
- **Date:** 2026-04-01
- **Decision Makers:** Developer OS Architecture & Security Owners
- **Domain / Scope:** Application Security, APIs, Infrastructure, Supply Chain
- **Related Links:** [SECURITY.md](../../SECURITY.md), [docs/security-baseline.md](../../docs/security-baseline.md), [checklists/owasp-asvs.md](../../checklists/owasp-asvs.md)

---

## 1. Context & Problem Statement

Modern SaaS, CRM, ERP, and billing applications routinely handle PII, credentials, tenant business records, and financial transactions. Treating security as a late-stage hardening phase leads to systemic flaws (BOLA/IDOR, missing RLS, SQL/NoSQL injection, XSS, weak secret hygiene, unverified webhooks) that are expensive to retrofit and create regulatory and breach liability.

## 2. Decision Drivers

- Enforce verifiable baseline controls across Node.js/Express, Next.js, PHP 8.3+/Laravel, React Native, and PostgreSQL/MySQL/MongoDB stacks.
- Protect multi-tenant systems from cross-tenant exposure even in the presence of application-layer bugs.
- Eliminate committed secrets and vulnerable supply-chain artifacts before merge.
- Provide clear, testable acceptance criteria for CI and human/AI code review.

## 3. Considered Options

1. **Option A — Advisory security guidelines (opt-in per project):** Low friction, high variance, unacceptable breach risk.
2. **Option B — OWASP ASVS Level 3 universally from day one:** Excessive cost and operational friction for early internal tools and low-risk web apps.
3. **Option C — OWASP Top 10 + API Top 10 + ASVS Level 2 minimum baseline, with targeted L3 controls for auth/billing/multi-tenant boundaries:** Strong, auditable, pragmatic enterprise default.

## 4. Decision Outcome

Chosen option: **Option C — Mandatory ASVS Level 2 minimum baseline with targeted Level 3 controls on critical boundaries**.

Every project derived from Developer OS MUST ship with:
1. **Parameterized queries / bound statements only** (zero string-concatenated SQL or unvalidated dynamic Mongo operators).
2. **Server-side authorization on every mutation and private read** (RBAC/ABAC + tenant scope + object ownership; fail closed).
3. **Defense-in-depth multi-tenant isolation** (PostgreSQL RLS `FORCE`, tenant-prefixed Redis/object keys, negative cross-tenant tests).
4. **Input validation at every trust boundary** (Zod/Valibot/FormRequest/DTO) with strict output encoding and CSP.
5. **Password hashing with Argon2id** (or bcrypt cost >= 12); secure cookies (`HttpOnly`, `Secure`, `SameSite`) for web auth; Keychain/SecureStore for mobile tokens (never `localStorage` or `AsyncStorage`).
6. **Zero committed secrets** enforced via pre-commit and CI `gitleaks`; lockfile pinning, Dependabot, `audit`, and container scanning (Trivy).
7. **Structured security audit logging** with correlation IDs and automated PII/secret redaction.

High-assurance boundaries (authentication, password reset, MFA, cryptographic signing, payment webhooks, ledgers) apply targeted ASVS L3 rigor (short-lived rotated tokens, idempotency, dual-approval workflows, hardware/KMS-backed keys).

## 5. Consequences

### Positive
- Prevents entire vulnerability classes (SQLi, BOLA, XSS, credential leaks) structurally on the first pass.
- Aligns derived systems naturally with SOC 2 Type II, ISO 27001, GDPR, and PCI DSS SAQ A audits.

### Negative / Trade-Offs
- Slightly higher initial scaffolding effort (RLS policies, validation schemas, CI security scanners, negative tests).
- Developers cannot merge "temporary" auth bypasses or hardcoded secrets into `main`.

## 6. Verification & Enforcement

- Automated CI gates: `gitleaks`, ESLint/PHPStan security rules, dependency audit, CodeQL/SAST, Trivy container scan.
- Pre-release gate: [checklists/security-audit.md](../../checklists/security-audit.md) and [checklists/owasp-asvs.md](../../checklists/owasp-asvs.md).
- Any exception requires a time-boxed risk-acceptance entry approved by the security owner via a follow-up ADR.
