# Documentation & ADR Standards

> **Scope:** Technical documentation lifecycle, Architecture Decision Records (ADRs), API docs, runbooks, inline comments, and doc-rot prevention.  
> **Core Rule:** Document **decisions, invariants, contracts, and operational procedures** — never restate what clean typed code already says.

---

## 1. Documentation Taxonomy Matrix

| Document Type | Location | Audience | Update Trigger | Max Shelf Life |
|---|---|---|---|---|
| **README.md** | Repo root & package roots | New engineer / AI agent | Setup, scripts, env, or architecture change | Always current |
| **ADRs** | `docs/adr/NNNN-kebab-title.md` | Staff engineers, reviewers, future maintainers | Significant architectural/tradeoff decision | **Immutable** once Accepted (supersede with new ADR) |
| **API Spec (OpenAPI 3.1)** | `docs/api/openapi.yaml` (or generated) | API consumers, frontend/mobile teams | Every route/schema change (CI verified) | Always current |
| **Operational Runbooks** | `docs/runbooks/<alert-or-task>.md` | On-call SRE / backend engineer | Every new alert, queue, migration, or DR procedure | Reviewed quarterly |
| **Domain Specs / Glossaries** | `docs/domains/<context>.md` | Product + Engineering | New business invariant, state machine, tax/billing rule | Updated with PR |
| **Inline Comments / JSDoc / PHPDoc** | In source files | Engineer reading the file | Non-obvious **WHY**, invariant, workaround, or public contract | Same PR as code |

---

## 2. Canonical ADR Format (MADR-Lite)

File name: `docs/adr/0014-postgresql-rls-multi-tenancy.md`

```markdown
# ADR-0014: Use PostgreSQL Row-Level Security for Pool Multi-Tenancy

- **Status:** Proposed | Accepted | Deprecated | Superseded by ADR-XXXX
- **Date:** 2026-01-15
- **Decision Makers:** Architecture, Security, Platform
- **Context / Scope:** All B2B SaaS tenant-owned tables

## Context
Why is this decision needed now? What constraints, SLOs, compliance, or risks apply?

## Decision Drivers
- Zero cross-tenant leakage even if a developer omits a `WHERE tenant_id = ?` clause
- Operational simplicity under 10k tenants on a single RDS/managed Postgres cluster

## Considered Options
1. App-layer predicates only
2. Schema-per-tenant (Bridge)
3. Shared schema + PostgreSQL RLS + composite FKs (Chosen)

## Decision
State the chosen option clearly and concretely (including non-goals).

## Consequences
- **Positive:** Defense-in-depth enforced at DB engine; single migration stream.
- **Negative / Risks:** Must use `SET LOCAL` inside every tx; app role must not have `BYPASSRLS`.
- **Verification:** CI negative isolation test suite + PgBouncer pool-reuse test.
```

---

## 3. Inline Comment Standard (Explain WHY, Not WHAT)

### Good
```ts
// Acquire advisory lock per tenant fiscal year before allocating sequential
// invoice numbers: legal compliance prohibits gaps, so Postgres SERIAL/SEQUENCE
// cannot be used (rolled-back transactions leave gaps).
await tx.execute(sql`SELECT pg_advisory_xact_lock(hashtext(${lockKey}))`);
```

### Bad (Delete on Sight)
```ts
// Increment counter by 1
counter += 1;

// Loop through all invoices
for (const invoice of invoices) { ... }
```

- **TODO/FIXME rule:** Never leave anonymous `// TODO: fix later`. Always format with owner/ticket: `// TODO(ENG-412): switch to batch endpoint once partner ships v2.`
- **Commented-out dead code:** Strictly forbidden — Git retains full history.

---

## 4. Operational Runbook Minimum Sections

Every critical service/alert runbook must fit on 1–2 screens and allow a half-asleep on-call engineer to act safely:
1. **Alert / Symptom & Customer Impact**
2. **Immediate Triage Commands / Dashboard Links** (read-only first!)
3. **Common Root Causes & Safe Mitigation Steps** (exact copy-pasteable commands)
4. **Rollback / Escalation Path**
5. **Post-Incident Verification Checklist**

---

## 5. Verification Checklist

- [ ] Public API/contract changes update OpenAPI spec / domain docs in the **same PR**.
- [ ] Non-trivial architectural tradeoffs (DB choice, auth flow, tenancy, async split, new vendor) have an ADR.
- [ ] Inline comments explain non-obvious invariants, edge cases, regulatory rules, or workarounds only.
- [ ] Zero commented-out dead code or unticketed `TODO`/`FIXME` comments.
- [ ] README quickstart commands verified end-to-end against clean environment.
