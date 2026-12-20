# CaldoAI Skills Integration Guide (Workflows & Architecture Execution)

> **Scope:** Structured engineering workflow acceleration, modular full-stack scaffolding, contract-first feature delivery, and automated PR/security review habits.

---

## 1. Execution Playbook

Apply CaldoAI workflow skills in a strict 5-stage loop for every non-trivial feature:

1. **Scope & Contract:** Define API endpoints (OpenAPI/Zod), DB tables/constraints/indexes, RBAC permission strings, tenant isolation strategy, and error codes **before** writing handlers.
2. **Vertical Slice:** Implement `domain` → `application` → `infrastructure` → `presentation` + UI states (`loading`/`empty`/`error`/`success`) for one cohesive capability at a time.
3. **Hardening Pass:** Run every new route/query/component through [../memory/forbidden-patterns.md](../memory/forbidden-patterns.md) and [../rules/security.md](../rules/security.md).
4. **Empirical Verification:** Execute formatter, typecheck, linter, unit + real-DB integration tests, build, and `gitleaks`.
5. **Review Summary:** Produce structured diff summary with severity-graded findings (`BLOCKER`/`HIGH`/`MEDIUM`/`LOW`/`NIT`), residual risks, and rollback plan.

---

## 2. Guardrails Against Scaffolding Drift (`MUST`)

- **Never generate half-wired demos.** No `// mock data here`, no stubbed `return true` auth checks, no `console.log("email sent")`.
- **Match target repo architecture.** Read existing sibling modules before generating a new feature module so naming, error types, logger calls, and test helpers stay uniform.
- **No speculative boilerplate.** Generate only files required by the active feature slice — avoid creating empty `interfaces/`, `factories/`, or `helpers/` folders "for later."
- **Respect dependency budgets.** Do not add new npm/composer packages when existing workspace libraries cover the requirement.

---

## 3. Code Review Output Format

When using CaldoAI review skills, emit findings in this exact structure:

```markdown
- **[SEVERITY]** `path/to/file.ts:42` — Short failure/exploit title
  - **Scenario:** Concrete trigger showing how it breaks or can be exploited.
  - **Fix:** Minimal exact code/design remediation.
```
