# Documentation Templates

Copy-paste engineering document templates aligned with Developer OS architecture, security, and operational standards. Remove unused sections only when explicitly marked optional—keep security, rollback, and verification sections intact.

---

## Template Index

| Template | When to Use | Typical Owner |
|---|---|---|
| [ADR (`adr.md`)](./adr.md) | Permanent architectural decision with trade-offs & consequences | Tech Lead / Architect |
| [RFC (`rfc.md`)](./rfc.md) | Cross-team or contentious design proposal needing feedback before coding | Staff / Senior Engineer |
| [PRD (`prd.md`)](./prd.md) | Problem framing, scope, non-goals, KPIs, and acceptance criteria | Product / Eng Lead |
| [TDD (`tdd.md`)](./tdd.md) | Technical Design Document for non-trivial feature implementation | Feature Owner |
| [API Spec (`api-spec.md`)](./api-spec.md) | REST endpoint contract, schemas, authz, idempotency, RFC 9457 errors | Backend Lead |
| [Migration Plan (`migration-plan.md`)](./migration-plan.md) | Zero-downtime expand-contract DB or platform migration | Backend / DBA / SRE |
| [Security Assessment (`security-assessment.md`)](./security-assessment.md) | Threat model, trust boundaries, OWASP controls, residual risk sign-off | Feature Owner + AppSec |
| [Runbook (`runbook.md`)](./runbook.md) | Actionable alert/on-call triage, diagnosis, mitigation, and escalation | Service Owner / SRE |
| [Postmortem (`postmortem.md`)](./postmortem.md) | Blameless incident review, timeline, root causes, and corrective actions | Incident Commander |
| [Release Notes (`release-notes.md`)](./release-notes.md) | Customer-facing or internal release announcement | Release Manager |
| [Onboarding (`onboarding.md`)](./onboarding.md) | First-week setup & architecture ramp guide for new engineers | Team Lead |

---

## Usage Rules

1. Copy the template into your project's `docs/` or `architecture/adr/` directory rather than editing the template in place.
2. Replace all `[bracketed placeholders]` before requesting review.
3. For Architecture Decision Records stored directly in this repository, see [`../../architecture/adr/README.md`](../../architecture/adr/README.md).
