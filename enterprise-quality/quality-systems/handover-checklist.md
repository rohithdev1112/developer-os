# Handover Checklist

> **Type:** Engineering, Operations & Repository Ownership Transition Checklist  
> **Base Contract:** [AGENTS.md](../../AGENTS.md) · [documentation-standards.md](../../.ai/standards/documentation-standards.md) · [onboarding.md](../../docs/templates/onboarding.md)  
> **Companions:** [client-delivery-checklist.md](./client-delivery-checklist.md) · [production-readiness-checklist.md](./production-readiness-checklist.md) · [runbook.md](../../docs/templates/runbook.md) · [maintenance-checklist.md](./maintenance-checklist.md)

---

## 1. Access, Accounts & Security Transition `[BLOCKER]`

- [ ] Complete inventory of cloud accounts, DNS/registrars, repositories, CI/CD, container registries, APM/logs, error tracking, email/SMS, payment, and AI/MCP providers compiled.
- [ ] Receiving owners granted least-privilege admin access with hardware/app MFA enforced.
- [ ] Outgoing team credentials, PATs, SSH keys, service-account keys, and webhook signing secrets scheduled for rotation immediately post-handover.
- [ ] Secrets stored strictly in managed secret vault with documented key-to-service mapping (zero plaintext transfer).
- [ ] `.env.example` validated 100% in sync with runtime schema via [validate-env.mjs](../../automation/scripts/validate-env.mjs).
- [ ] Billing ownership and cloud budget alerts transferred to receiving organization.

## 2. Repository, Build & Environment Reproducibility `[BLOCKER]`

- [ ] Receiving engineer clones repo cold and executes setup, tests, and production build cleanly within `< 60 min` using README instructions.
- [ ] Branch protection rules, `CODEOWNERS`, required CI checks, and release tagging workflows verified active.
- [ ] Automation scripts documented and verified ([scripts/README.md](../../scripts/README.md), [automation/scripts/README.md](../../automation/scripts/README.md)).
- [ ] Dev/staging/production environment matrix, URLs, deployment triggers, and artifact registries documented.
- [ ] Rollback procedure rehearsed or walked through step-by-step (`< 5 min` digest revert + flag kill-switch).

## 3. Architecture, Data & Integrations `[HIGH]`

- [ ] System architecture diagram, bounded contexts, and critical data flows reviewed live.
- [ ] Full ADR archive present and current (`docs/adr/`).
- [ ] Database schema, ER overview, RLS/multi-tenancy boundaries, migration workflow, backup schedule, and last verified restore date handed over.
- [ ] OpenAPI 3.1 spec, event schemas, cron schedules, background queues, and DLQ replay procedures reviewed.
- [ ] External third-party integrations documented (owner, SLA, rate limits, fallback behavior, webhook secrets, renewal dates).
- [ ] AI agents, prompts, and MCP server configs handed over per [ai-ecosystem/README.md](../../ai-ecosystem/README.md).

## 4. Operational Readiness & Known State `[HIGH]`

- [ ] Runbooks exist and are verified for every paging alert, outage recovery, DB restore, secret rotation, and deployment failure.
- [ ] Dashboards, SLO definitions, alert routing, and on-call schedule transferred and test-paged to receiving team.
- [ ] Open defects (`S1`–`S4`), risk register, active waivers, and prioritized technical debt register ([technical-debt-checklist.md](./technical-debt-checklist.md)) explicitly reviewed.
- [ ] Upcoming renewals/expiries within `90 days` listed (TLS certs, domains, signing keys, SaaS contracts, EOL runtimes).
- [ ] Shadow / reverse-shadow transition completed (receiving team executes one deploy or drill observed by outgoing team).

## 5. Knowledge Transfer Sign-Off `[STANDARD]`

- [ ] Recorded architecture & ops walkthrough sessions stored in receiving team's knowledge base.
- [ ] Outgoing contact availability window (transition support) and end date formally defined.
- [ ] Post-transition access revocation ticket scheduled to execute automatically at end of transition window.

---

## 6. Handover Verification Matrix

| Transition Area | Outgoing Owner | Receiving Owner | Shadow Verified? | Revocation Date |
|---|---|---|---|---|
| Repository, CI/CD & Releases | — | — | `☐` | — |
| Cloud, DNS, Secrets & Billing | — | — | `☐` | — |
| Database, Backups & DR | — | — | `☐` | — |
| Monitoring, Alerts & On-Call | — | — | `☐` | — |
| Third-Party APIs & Licenses | — | — | `☐` | — |
| Open Debt, Risks & Roadmap | — | — | `☐` | — |
