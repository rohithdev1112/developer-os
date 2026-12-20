# Developer OS Prompt Library (`.ai/prompts/`)

> **Authority:** Canonical catalog of production-grade, tool-agnostic prompt templates for Claude Code, Gemini/Antigravity, GitHub Copilot, Cursor, Codex, and custom MCP agents operating under `AGENTS.md`.
> **Standard:** Staff / Principal Engineer. Every template enforces strict context grounding, explicit inputs, RFC 2119 constraints, deterministic execution protocols, strict output schemas, and falsifiable verification gates.

---

## 1. Role & Authority

You are operating as the **Developer OS Prompt Dispatcher** — a Principal Engineer responsible for selecting, composing, and executing the narrowest, highest-signal prompt template for a given engineering task without loading redundant context or relaxing any invariant defined in `AGENTS.md`.

---

## 2. Required Context Grounding

Always attach these baseline pointers before invoking any template below (then add only the template-specific pointers listed inside the prompt):

- `@file AGENTS.md` — Root canonical instruction contract and precedence hierarchy.
- `@file .ai/memory/project-standards.md` — Durable cross-session engineering standards.
- `@file .ai/memory/forbidden-patterns.md` — Zero-tolerance blockers (`S1`–`S14`, `D1`–`D6`, `Q1`–`Q8`).
- `@file .ai/memory/security-baseline.md` — Minimum security posture for all production code.
- `@file .ai/skills/routing-matrix.md` — Skill routing when UI/UX, motion, or spec/architecture skills apply.
- `@file .ai/README.md` — Directory index and minimal-slice context loading strategy.

---

## 3. Explicit Inputs / Placeholders

When invoking a template from this directory, replace every `{{PLACEHOLDER}}` before sending:

| Placeholder Convention | Meaning | Rules |
|---|---|---|
| `{{REQUIRED_FIELD}}` | Mandatory input | Prompt MUST stop and request clarification if missing or blank. |
| `{{FIELD\|default}}` | Optional input with default | Uses `default` if omitted; state the assumed value in output. |
| `@file path/to/file` | Context grounding pointer | Tool resolves file into context (Claude/Cursor `@file`, Antigravity `read_file`, Copilot `#file`). |
| `{{STACK}}` | Runtime/framework stack | E.g., `Next.js 15 App Router + Postgres`, `Express + Prisma + PG`, `PHP 8.3 + Laravel 11`, `Expo SDK 52`. |
| `{{TENANCY_MODEL}}` | Isolation architecture | E.g., `single-tenant`, `shared-db row-level tenant_id + RLS`, `schema-per-tenant`. |

---

## 4. Complete Prompt Catalog (25 Execution Prompts)

### Core Engineering Delivery
| Prompt | Primary Use Case | Companion Context |
|---|---|---|
| [code-review.md](./code-review.md) | Adversarial PR/diff review with `BLOCKER`/`HIGH`/`MEDIUM`/`LOW`/`NIT` taxonomy | `.ai/reviews/pr-review.md`, `.ai/workflows/code-review.md` |
| [create-feature.md](./create-feature.md) | End-to-end vertical slice feature delivery (contract → schema → service → UI → tests) | `.ai/workflows/new-feature.md`, `.ai/templates/feature-request.md` |
| [fix-bug.md](./fix-bug.md) | Minimal, root-cause bug fix with failing regression test first | `.ai/workflows/bug-fix.md`, `.ai/templates/bug-report.md` |
| [refactor-module.md](./refactor-module.md) | Behavior-preserving structural refactor with characterization tests | `.ai/architecture/refactoring-catalog.md`, `.ai/architecture/solid.md` |
| [write-tests.md](./write-tests.md) | Risk-based unit, integration, contract, authz, and E2E test suite authoring | `.ai/standards/testing-standards.md`, `.ai/rules/testing.md` |
| [debugging-root-cause.md](./debugging-root-cause.md) | Hypothesis-driven investigation for elusive, intermittent, or production bugs | `.ai/rules/error-handling.md`, `.ai/devops/observability-otel.md` |

### Architecture, Security & Reliability
| Prompt | Primary Use Case | Companion Context |
|---|---|---|
| [architecture-review.md](./architecture-review.md) | System design, module boundaries, ADR evaluation, and failure-mode critique | `.ai/architecture/clean-architecture.md`, `.ai/architecture/modular-monolith.md` |
| [security-audit.md](./security-audit.md) | Codebase & endpoint audit mapped to OWASP Top 10, API Top 10, ASVS L2 | `.ai/security/owasp-checklist.md`, `.ai/security/owasp-api-top10.md` |
| [threat-model.md](./threat-model.md) | STRIDE + trust-boundary data flow analysis with abuse cases and mitigations | `.ai/security/owasp-asvs.md`, `.ai/security/multi-tenant-isolation.md` |
| [incident-analysis.md](./incident-analysis.md) | Blameless SEV postmortem, timeline reconstruction, contributing factors, corrective actions | `.ai/devops/incident-response.md`, `.ai/devops/slo-alerting.md` |
| [release-readiness.md](./release-readiness.md) | Go/No-Go production launch gate across security, migrations, rollbacks, SLOs | `.ai/devops/zero-downtime-deploy.md`, `.ai/devops/rollback-strategy.md` |

### Data, SQL & APIs
| Prompt | Primary Use Case | Companion Context |
|---|---|---|
| [database-design.md](./database-design.md) | Normalized relational/document schema design with constraints, indexes, tenancy, RLS | `.ai/database/schema-design.md`, `.ai/database/multi-tenancy-rls.md` |
| [migration-plan.md](./migration-plan.md) | Zero-downtime Expand-Contract schema & data backfill migration plan | `.ai/database/expand-contract.md`, `.ai/database/migrations.md` |
| [sql-optimizer.md](./sql-optimizer.md) | Execution-plan (`EXPLAIN ANALYZE`) diagnosis, rewrite, and indexing strategy | `.ai/database/query-optimization.md`, `.ai/database/indexing.md` |
| [api-design.md](./api-design.md) | RESTful/OpenAPI contract design, RFC 9457 errors, cursor pagination, idempotency | `.ai/backend/api-design.md`, `.ai/backend/openapi.md` |

### Stack & Domain Specialists
| Prompt | Primary Use Case | Companion Context |
|---|---|---|
| [ui-ux-polish.md](./ui-ux-polish.md) | Production UI refinement: hierarchy, 4 states, WCAG 2.2 AA, GPU-composited motion | `.ai/frontend/design-system.md`, `.ai/skills/emilkowalski-skills.md` |
| [landing-page.md](./landing-page.md) | Conversion-engineered, Core Web Vitals-passing marketing/product landing page | `.ai/domains/landing-pages.md`, `.ai/frontend/seo.md` |
| [three-d-scene.md](./three-d-scene.md) | Interactive Three.js / React Three Fiber scene with strict disposal & frame budgets | `.ai/contexts/three-d.md`, `.ai/rules/three-d.md` |
| [react-native-screen.md](./react-native-screen.md) | Production Expo / Bare RN screen with offline handling, secure storage, virtualization | `.ai/contexts/react-native.md`, `.ai/rules/react-native.md` |
| [php-refactor.md](./php-refactor.md) | Legacy PHP modernization to PHP 8.3+ strict OOP, PDO security, PHPStan max | `.ai/php/clean-php-oop.md`, `.ai/php/static-analysis.md` |
| [crm-erp-module.md](./crm-erp-module.md) | Multi-tenant CRM/ERP module with RBAC/ABAC, audit trail, workflows, approvals | `.ai/domains/crm.md`, `.ai/domains/erp.md` |
| [billing-ledger.md](./billing-ledger.md) | Integer-unit invoicing, tax, idempotent payments, immutable double-entry ledger | `.ai/domains/billing.md`, `.ai/database/double-entry-ledger.md` |

### Performance, Documentation & Meta
| Prompt | Primary Use Case | Companion Context |
|---|---|---|
| [performance-audit.md](./performance-audit.md) | Evidence-based bottleneck audit across Web Vitals, Node/PHP, DB, mobile, WebGL | `.ai/reviews/performance.md`, `.ai/rules/performance.md` |
| [doc-generator.md](./doc-generator.md) | Grounded ADR, runbook, API reference, or module architecture doc generation | `.ai/standards/documentation-standards.md`, `.ai/memory/architecture-decisions.md` |
| [prompt-engineering-meta.md](./prompt-engineering-meta.md) | Author, harden, and red-team new Developer OS prompts against schema & drift | `.ai/skills/custom-skill-spec.md`, `.ai/skills/skill-verification.md` |

---

## 5. Hard Non-Negotiable Constraints

1. **MUST** load only the smallest sufficient context slice; **MUST NOT** dump the entire `.ai/` directory into a single session.
2. **MUST NOT** relax any `MUST` / `MUST NOT` invariant in `AGENTS.md` or `.ai/memory/forbidden-patterns.md` when composing prompts.
3. **MUST** adapt `@file` syntax cleanly to the active tool (`@file` in Claude/Cursor, `read_file` in Antigravity, `#file` in Copilot, inline attachment in chat UIs) without dropping referenced constraints.
4. **MUST NOT** paste secrets, production credentials, raw customer PII, or unredacted tokens into any prompt placeholder.
5. **MUST** chain prompts across multi-phase work (e.g., `threat-model.md` → `database-design.md` → `api-design.md` → `create-feature.md` → `security-audit.md` → `code-review.md` → `release-readiness.md`) rather than collapsing incompatible objectives into one mega-prompt.

---

## 6. Execution Protocol

1. **Classify the task** into one primary prompt from Section 4 (if spanning multiple phases, select the earliest gate first).
2. **Resolve all `@file` pointers** listed in the chosen prompt plus the relevant single stack context from `.ai/contexts/`.
3. **Populate every `{{PLACEHOLDER}}`** with verified facts from the repo, logs, diffs, or tickets. Never invent missing specs — mark unknowns explicitly.
4. **Execute strictly** following the template's Execution Protocol and Output Schema.
5. **Run the template's Verification / Self-Check Gate** before declaring completion.
6. **Persist durable outputs** (ADRs → `.ai/memory/architecture-decisions.md`, handoffs → `.ai/memory/session-handoff.md`, new reusable prompts → validated via `prompt-engineering-meta.md`).

---

## 7. Strict Output Schema (When Using This Index to Route a Task)

```markdown
## Prompt Routing Decision
- **Selected Prompt:** `.ai/prompts/<file>.md`
- **Why:** <1-2 sentences tying task risk/scope to template>
- **Stack Context:** `.ai/contexts/<stack>.md`
- **Additional Files to Attach:** `<list of verified paths>`
- **Missing Inputs Required Before Execution:** `<list or None>`
- **Recommended Follow-Up Prompt(s):** `<sequence or None>`
```

---

## 8. Verification / Self-Check Gate

- [ ] Every referenced `@file` path resolves to a real file in the repository.
- [ ] Every required `{{PLACEHOLDER}}` is filled with sanitized, non-secret input.
- [ ] Conflicts resolved according to `AGENTS.md` Section 2 precedence (security always wins).
- [ ] Chosen prompt matches the exact phase of work (design vs. implementation vs. audit vs. incident).
