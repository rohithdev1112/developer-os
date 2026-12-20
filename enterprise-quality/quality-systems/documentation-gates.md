# Documentation Gates

> **Type:** Mandatory Documentation, Contract & Traceability Gate Specification  
> **Base Contract:** [AGENTS.md](../../AGENTS.md) · [documentation-standards.md](../../.ai/standards/documentation-standards.md) · [api-standards.md](../../.ai/standards/api-standards.md) · [docs/README.md](../../docs/README.md)  
> **Companions:** [docs/templates/README.md](../../docs/templates/README.md) · [generate-adr.ps1](../../scripts/generate-adr.ps1) · [ai-documentation-workflow.md](../../ai-ecosystem/agents/ai-documentation-workflow.md) · [generate-changelog.mjs](../../automation/scripts/generate-changelog.mjs)

---

## 1. Documentation Trigger Matrix

| Change Type | Required Artifact | Canonical Template / Tool | Gate Severity |
|---|---|---|---|
| New repo / service / package | Root `README.md`, `.env.example`, onboarding guide | [onboarding.md](../../docs/templates/onboarding.md) | `[BLOCKER]` |
| Significant architectural / vendor / schema tradeoff | Immutable ADR (`docs/adr/NNNN-*.md`) | [adr.md](../../docs/templates/adr.md) + [generate-adr.ps1](../../scripts/generate-adr.ps1) | `[BLOCKER]` |
| Public / internal API route or schema change | Updated OpenAPI 3.1 spec + breaking-change notice | [api-spec.md](../../docs/templates/api-spec.md) + [openapi.md](../../.ai/backend/openapi.md) | `[BLOCKER]` |
| Database schema migration | Migration plan + rollback + lock impact note | [migration-plan.md](../../docs/templates/migration-plan.md) | `[BLOCKER]` |
| New alert, queue, job, or DR procedure | Operational runbook | [runbook.md](../../docs/templates/runbook.md) | `[HIGH]` |
| Production feature / major initiative | PRD / RFC / TDD | [prd.md](../../docs/templates/prd.md) · [rfc.md](../../docs/templates/rfc.md) · [tdd.md](../../docs/templates/tdd.md) | `[HIGH]` |
| Release tag `vX.Y.Z` | `CHANGELOG.md` + release notes | [release-notes.md](../../docs/templates/release-notes.md) + [generate-changelog.mjs](../../automation/scripts/generate-changelog.mjs) | `[BLOCKER]` |
| Severity-1 / Severity-2 incident | Blameless postmortem | [postmortem.md](../../docs/templates/postmortem.md) | `[HIGH]` |
| New trust boundary / auth / payment flow | Security assessment / threat model | [security-assessment.md](../../docs/templates/security-assessment.md) | `[BLOCKER]` |

---

## 2. Documentation Freshness SLA

| Artifact Class | Maximum Shelf Life / Review Cadence | Trigger to Fail Gate |
|---|---|---|
| `README.md` & local setup steps | Updated in same PR as script/env/setup change | Broken command or undocumented required env var |
| `.env.example` | Updated in same PR as config schema change | Missing env key or real secret present |
| OpenAPI 3.1 Spec | Synchronized on every API PR | Spec drift vs runtime route/DTO validator |
| Operational Runbooks | Reviewed quarterly (`<= 90 days`) | Missing owner, stale alert link, or untested rollback |
| ADRs | Immutable once Accepted | Direct edit to Accepted ADR without superseding ADR |
| Release Notes & `CHANGELOG.md` | Generated per release tag | Unreleased breaking change or missing upgrade notes |
| Postmortems | Drafted `< 48h`, finalized `< 5 business days` | Missing root cause, timeline, or tracked action items |

---

## 3. Operational Documentation Gate Checklist

### Repository & Setup Integrity `[BLOCKER]`

- [ ] Root and affected package `README.md` documents prerequisites, exact install/dev/test/build commands, and architecture entry points.
- [ ] `.env.example` lists every required and optional variable with safe placeholder values and description (zero real credentials).
- [ ] Environment variable validation schema matches `.env.example` per [validate-env.mjs](../../automation/scripts/validate-env.mjs) and [env-config-standards.md](../../.ai/standards/env-config-standards.md).
- [ ] Repository links and structural integrity verified via [validate-repo.ps1](../../scripts/validate-repo.ps1) with zero broken relative links.

### Architectural & Contract Documentation `[BLOCKER]`

- [ ] ADR created via [generate-adr.ps1](../../scripts/generate-adr.ps1) for any new framework, DB engine, auth mechanism, tenancy model, or cross-service contract.
- [ ] Accepted ADRs remain unmodified; superseded decisions cross-link bidirectionally.
- [ ] OpenAPI 3.1 / event schemas updated in the same PR as route, status-code, pagination, or payload changes.
- [ ] Deprecated endpoints carry `Deprecation` / `Sunset` dates and migration instructions.
- [ ] Domain invariants, tax/billing rules, and state machines documented in domain specs.

### Operational & Security Documentation `[HIGH]`

- [ ] Database migration plan documents expand/contract phases, estimated lock duration, backfill strategy, and rollback path.
- [ ] Every new alert, queue DLQ, or critical service path links to an actionable runbook with owner and escalation path.
- [ ] Security assessment / threat model updated for auth, PII, tenant-isolation, upload, webhook, or payment changes.
- [ ] Backup/restore verification steps and RPO/RTO targets recorded per [disaster-recovery.md](../../.ai/devops/disaster-recovery.md).
- [ ] AI configuration and MCP tool changes synchronized with [ai-ecosystem/README.md](../../ai-ecosystem/README.md).

### Release & Code Documentation `[STANDARD]`

- [ ] `CHANGELOG.md` updated automatically via [generate-changelog.mjs](../../automation/scripts/generate-changelog.mjs) from Conventional Commits.
- [ ] Release notes document user-visible changes, breaking changes, required config/migration steps, and known limitations.
- [ ] Public exported functions, types, and non-obvious invariants carry concise JSDoc/PHPDoc explaining **why**, constraints, and error modes.
- [ ] Zero stale `TODO` comments lacking owner/ticket ID, zero commented-out code, and zero fabricated/placeholder doc sections.
- [ ] Markdown lint / formatting clean; tables and links render accurately.

---

## 4. Pass / Conditional / Block Criteria

| Disposition | Criteria |
|---|---|
| **PASS** | Every triggered artifact from Section 1 updated in the same PR; zero broken links; zero API/env drift; immutable ADR rule respected |
| **CONDITIONAL** | Non-contract `[STANDARD]` doc polish or postmortem action follow-up tracked with owner and deadline `<= 7 days` |
| **BLOCK** | Missing ADR on major tradeoff, API spec drift, undocumented required env var, missing migration rollback plan, missing runbook on critical alert, or broken links |

---

## 5. Gate Evidence Record

| Field | Required Value |
|---|---|
| PR / Release Reference | PR # or `vX.Y.Z` tag |
| Artifacts Updated | Relative paths to README, ADR, OpenAPI, Runbook, Changelog |
| Link / Spec Validation | Output of `validate-repo` / OpenAPI linter / `validate-env` |
| Reviewer / Tech Writer | Approver handle + timestamp |
| Disposition | `PASS` / `CONDITIONAL` / `BLOCK` |
