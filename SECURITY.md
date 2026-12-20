# Security Policy

## Security Baseline

This Developer OS enforces **security-by-default** across every project, template, workflow, and AI agent contract:

- **OWASP Top 10 (Web)** — `.ai/security/owasp-top10.md`
- **OWASP API Security Top 10** — `.ai/security/owasp-api-top10.md`
- **OWASP ASVS Level 2 (minimum)** — `.ai/security/owasp-asvs.md`
- **Multi-Tenant Isolation** (CRM / ERP / Billing) — `.ai/security/multi-tenant-isolation.md`
- **Secret Management & Leak Prevention** — `.ai/security/secrets.md` and `.gitleaks.toml`
- **Supply Chain Security** — lockfile pinning, Dependabot, `npm audit` / `composer audit`, Trivy, CodeQL

## Supported Versions

| Version | Supported |
|---|---|
| `1.x` (`main`) | Yes |
| `< 1.0` | No |

## Reporting a Vulnerability

If you discover a security flaw in a template, workflow, script, Dockerfile, MCP policy, or rule:

1. **Do NOT open a public issue.**
2. Report privately via GitHub Security Advisories (`Security -> Advisories -> Report a vulnerability`) or to your organization's security contact (`SECURITY_CONTACT_EMAIL`).
3. Include:
   - Affected file path(s) and commit SHA
   - Reproduction steps or proof-of-concept
   - Impact assessment (CWE/OWASP category if known)
   - Suggested remediation (optional)

## Response SLA

| Severity | Initial Ack | Target Remediation |
|---|---|---|
| Critical (CVSS 9.0–10.0) | 24 hours | 48–72 hours |
| High (CVSS 7.0–8.9) | 48 hours | 7 days |
| Medium (CVSS 4.0–6.9) | 5 business days | 30 days |
| Low (CVSS 0.1–3.9) | 10 business days | Next minor release |

## Mandatory Controls in Derived Projects

1. Zero committed secrets, API keys, private keys, or production connection strings.
2. Pre-commit and CI secret scanning enabled (`gitleaks`).
3. Dependabot / automated dependency updates enabled.
4. Branch protection enabled on `main` requiring PR review and green CI/security checks.
5. Security headers, CSRF protection, rate limiting, and audit logging configured prior to launch.
