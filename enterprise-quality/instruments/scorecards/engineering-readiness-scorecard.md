# Engineering Readiness Scorecard

> **Machine-Readable Weights:** [./scorecard-weights.json](./scorecard-weights.json)  
> **Authority:** Inherits [../../../AGENTS.md](../../../AGENTS.md), [../../../.ai/standards/base-contract.md](../../../.ai/standards/base-contract.md), [../../../.ai/memory/forbidden-patterns.md](../../../.ai/memory/forbidden-patterns.md), and [../../../checklists/production-launch.md](../../../checklists/production-launch.md).  
> **Pass Threshold:** `>= 80.0 / 100.0` with **zero active vetoes** and every category meeting its floor score.

---

## 1. Scoring Mechanics

- Score each category on `0.0–5.0` (half-point steps permitted).
- Weighted contribution formula: `weighted = (category_score / 5) * weight`.
- Total score: `sum(weighted)` across all 10 categories (weights sum to `100`).
- **Evidence rule:** Every score `>= 3.0` requires verifiable evidence (CI run, test report, scan output, schema/ADR link, or runbook). Unverified claims default to `2.0` maximum.

| Score | Anchor | Definition |
|---:|---|---|
| `5.0` | Exemplary | Automated enforcement, continuous verification, zero open defects, documented trade-offs. |
| `4.0` | Production-Strong | Meets full standard across critical paths; minor tracked improvements only. |
| `3.0` | Baseline Compliant | Meets minimum Developer OS gate; manual checks still present on secondary paths. |
| `2.0` | Partial | Ad-hoc or incomplete controls; notable coverage or enforcement gaps. |
| `1.0` | Weak | Isolated effort only; systemic violations or missing controls. |
| `0.0` | Absent / Broken | Control missing, bypassed, or actively failing in production. |

---

## 2. Weighted Scoring Rubric (100 Points)

| Category | Weight | Veto | Floor | 5.0 Criteria | 3.0 Criteria | 0–2.0 Failure Signal | Primary References |
|---|---:|:---:|---:|---|---|---|---|
| **Security & Privacy** (`security`) | `18` | **YES** | `4.0` | ASVS L2/L3 verified, SAST/DAST/SCA clean, server-side RBAC/ABAC + tenant isolation proven by tests, secrets vaulted, audit logs immutable. | Core OWASP Top 10 & API Top 10 controls enforced, parameterized queries, validated inputs, no High/Critical CVEs. | Missing authz, IDOR/BOLA, raw SQL/NoSQL injection, leaked secret, unhashed/weak passwords. | [owasp-asvs.md](../../../checklists/owasp-asvs.md) · [security-audit.md](../../../checklists/security-audit.md) · [owasp-api-top10.md](../../../.ai/security/owasp-api-top10.md) |
| **Architecture & Modularity** (`architecture`) | `14` | **YES** | `3.5` | Clear domain/application/infra boundaries, ADR history current, acyclic dependencies, documented failure modes and tenancy model. | Layered separation respected, framework isolated from domain core, no circular module coupling. | Business logic inside controllers/UI, God modules, unapproved cross-boundary DB access. | [clean-architecture.md](../../../.ai/architecture/clean-architecture.md) · [solid.md](../../../.ai/architecture/solid.md) · [anti-patterns.md](../../../.ai/architecture/anti-patterns.md) |
| **Domain & Data Integrity** (`domain_integrity`) | `12` | **YES** | `4.0` | DB constraints (`NOT NULL`, `UNIQUE`, `FK`, `CHECK`), reversible expand-contract migrations, idempotent mutations, exact decimals/minor units for money, immutable ledger/audit trail. | Core invariants enforced in DB and domain layer; migrations reversible; tenant scoping applied to all queries. | IEEE-754 floats for currency, app-only uniqueness, destructive single-deploy drops, cross-tenant query leak. | [schema-design.md](../../../.ai/database/schema-design.md) · [double-entry-ledger.md](../../../.ai/database/double-entry-ledger.md) · [database-migration.md](../../../checklists/database-migration.md) |
| **Testing & Quality Verification** (`testing`) | `12` | No | `3.0` | Balanced pyramid (unit, integration, contract, E2E), authz/tenant negative tests, deterministic CI runs, regression test per defect. | Automated unit + integration tests on critical flows; contract/typecheck green; smoke checks automated. | Manual-only QA, skipped/flaky suites, missing authz or failure-path tests. | [testing-standards.md](../../../.ai/standards/testing-standards.md) · [test-pyramid.md](../../../.ai/testing/test-pyramid.md) · [security-testing.md](../../../.ai/testing/security-testing.md) |
| **Performance & Scalability** (`performance`) | `10` | No | `3.0` | Budgets enforced in CI (Web Vitals / API p95 / mobile FPS / WebGL draw calls), indexed queries verified with `EXPLAIN`, load-tested ceilings, caching invalidation defined. | Pagination enforced, no N+1 on hot paths, key indexes present, bounded payloads and timeouts. | Unbounded `SELECT *`, unpaginated endpoints, severe N+1, missing timeout/retry budgets. | [performance/README.md](../../../.ai/performance/README.md) · [performance-web.md](../../../checklists/performance-web.md) · [threejs-performance.md](../../../checklists/threejs-performance.md) |
| **Observability & Incident Readiness** (`observability`) | `8` | No | `3.0` | OpenTelemetry traces/metrics/logs with redaction, SLOs + burn-rate alerts, runbooks linked to alerts, tested rollback and backup restore drill. | Structured JSON logs with correlation IDs, health/readiness probes, error tracking, on-call alert routing. | Unstructured `console.log`, PII/token logging, no alert thresholds, untested recovery. | [observability-otel.md](../../../.ai/devops/observability-otel.md) · [slo-alerting.md](../../../.ai/devops/slo-alerting.md) · [disaster-recovery.md](../../../checklists/disaster-recovery.md) |
| **CI/CD & Release Safety** (`ci_cd`) | `8` | No | `3.0` | Immutable artifacts, protected branches, required checks, supply-chain pinning, zero-downtime deploy, automated rollback trigger, SBOM/provenance. | Automated lint/typecheck/test/build/security-scan pipeline, staged rollout, conventional versioning & changelog. | Manual FTP/SSH deploys, bypassed branch protection, unpinned floating deps, no rollback path. | [cicd-standards.md](../../../.ai/standards/cicd-standards.md) · [zero-downtime-deploy.md](../../../.ai/devops/zero-downtime-deploy.md) · [test-matrix.yml](../../../automation/github/workflows/test-matrix.yml) |
| **Maintainability & Code Health** (`maintainability`) | `8` | No | `3.0` | Strict typing (`strict`, `noUncheckedIndexedAccess` / PHP `strict_types=1`), zero lint/type suppressions, low cyclomatic complexity, tracked dependency hygiene. | Consistent naming and folder conventions, explicit error handling, no dead code or `any` escapes. | Suppressed compiler/linter errors, silent `catch {}`, floating promises, stale critical deps. | [clean-code.md](../../../.ai/rules/clean-code.md) · [typescript.md](../../../.ai/rules/typescript.md) · [php-8-standards.md](../../../.ai/php/php-8-standards.md) |
| **Accessibility & UX Completeness** (`accessibility`) | `5` | No | `3.0` | WCAG 2.2 AA automated + manual AT audit, full keyboard nav, focus restoration, reduced-motion, all four UI states (loading/empty/error/success), non-WebGL fallback where applicable. | Semantic markup, labeled controls, contrast ratios met, empty/error/loading states present, responsive layouts. | Div-soup interactive controls, missing labels/focus states, unhandled failure states, contrast failures. | [accessibility-wcag.md](../../../checklists/accessibility-wcag.md) · [frontend-ui.md](../../../checklists/frontend-ui.md) · [ux-states.md](../../../.ai/ui-ux/ux-states.md) |
| **Documentation & Operational Handoff** (`documentation`) | `5` | No | `3.0` | Up-to-date README, OpenAPI/schema contracts, ADRs, runbooks, threat model, env var matrix, changelog, and onboarding path. | Setup/run/deploy docs accurate, API specs current, `.env.example` synced via validation script. | Missing setup instructions, undocumented env vars, stale architecture/API docs. | [documentation-standards.md](../../../.ai/standards/documentation-standards.md) · [openapi.md](../../../.ai/backend/openapi.md) · [validate-env.mjs](../../../automation/scripts/validate-env.mjs) |

---

## 3. Hard Veto Rules

If **any** rule below triggers, final grade is capped at **`F` (`VETOED`)** and release/delivery is **blocked** regardless of weighted total:

1. **Category floor breach on a veto category:** `security < 4.0`, `architecture < 3.5`, or `domain_integrity < 4.0`.
2. **Confirmed Critical or unmitigated High security vulnerability** (injection, RCE, SSRF, XSS, auth bypass, privilege escalation).
3. **Missing server-side authorization or cross-tenant isolation break** (BOLA/IDOR, unscoped cache/storage/queue/DB access).
4. **Floating-point arithmetic** in currency, tax, discount, invoice, or ledger balance calculations.
5. **Committed secret, private key, or plaintext/weak-hashed credential** (`MD5`, `SHA1`, unsalted `SHA256`).
6. **Missing verified rollback or backup/restore path** for stateful production systems.
7. **Forbidden pattern violation** listed in [../../../.ai/memory/forbidden-patterns.md](../../../.ai/memory/forbidden-patterns.md) lacking signed risk acceptance.

> **Waiver rule:** Veto waivers require written time-bounded sign-off (max 14 days for High, never for Critical/cross-tenant/ledger/secret exposure) from Engineering Lead + Security Lead + Product Owner, logged as a remediation ticket.

---

## 4. Grade Bands & Release Disposition

| Grade | Label | Weighted Total | Veto Active | Disposition | Required Action |
|---|---|---:|:---:|---|---|
| **A** | Exemplary | `90.00–100.00` | No | `PASS` | Approve GA / client delivery. Maintain posture in CI. |
| **B** | Production Ready | `80.00–89.99` | No | `PASS` | Approve GA; schedule backlog items for categories `< 4.0`. |
| **C** | Conditional Remediation | `70.00–79.99` | No | `CONDITIONAL` | Staging/canary only; **block GA** until total `>= 80.0` and all floors met. |
| **D** | Major Gaps | `55.00–69.99` | No | `BLOCKED` | Freeze feature expansion; execute remediation sprint before re-audit. |
| **F** | Fail / Vetoed | `0.00–54.99` | Or Any | `REJECT` | Block merge/release immediately; trigger security or incident escalation as applicable. |

---

## 5. Scorecard Worksheet

| Category | Weight | Score (0–5) | Weighted | Floor | Veto | Evidence Link / Artifact | Gap Summary |
|---|---:|---:|---:|---:|:---:|---|---|
| Security & Privacy | 18 | | | 4.0 | YES | | |
| Architecture & Modularity | 14 | | | 3.5 | YES | | |
| Domain & Data Integrity | 12 | | | 4.0 | YES | | |
| Testing & Quality Verification | 12 | | | 3.0 | No | | |
| Performance & Scalability | 10 | | | 3.0 | No | | |
| Observability & Incident Readiness | 8 | | | 3.0 | No | | |
| CI/CD & Release Safety | 8 | | | 3.0 | No | | |
| Maintainability & Code Health | 8 | | | 3.0 | No | | |
| Accessibility & UX Completeness | 5 | | | 3.0 | No | | |
| Documentation & Operational Handoff | 5 | | | 3.0 | No | | |
| **TOTAL** | **100** | — | **`/ 100`** | — | **Pass/Fail** | — | **Final Grade:** |

**Related Instruments:** [../audit-templates/full-project-audit-template.md](../audit-templates/full-project-audit-template.md) · [../audit-templates/security-and-debt-audit-template.md](../audit-templates/security-and-debt-audit-template.md) · [../review-matrices/domain-compliance-matrix.md](../review-matrices/domain-compliance-matrix.md) · [../../../checklists/pre-release.md](../../../checklists/pre-release.md)
