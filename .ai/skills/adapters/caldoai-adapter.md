# CaldoAI Skills Adapter

> **Source ID:** `caldoai` | **Env Var:** `CALDOAI_SKILLS_PATH` | **Vendor Policy:** Reference only — do NOT copy external skill files into `developer-os`.

## Binding Constraints When Using CaldoAI Skills

1. **Always load first:** [AGENTS.md](../../../AGENTS.md), [../../workflows/new-feature.md](../../workflows/new-feature.md), and [../../reviews/pr-review.md](../../reviews/pr-review.md).
2. **Architecture Integrity:** External workflow suggestions may never bypass Clean Architecture boundaries, RBAC/tenant isolation, or transactional outbox/idempotency rules.
3. **No Scaffold Shortcuts:** Generated scaffolds must pass strict TypeScript / PHP 8.3+ rules, Zod boundary validation, RFC 9457 error formatting, and secret hygiene.
4. **Verification Gate:** Treat multi-step agent output as incomplete until real lint, typecheck, tests, and build pass empirically.

## Fallback When Clone Is Unavailable

Use [../../workflows/new-feature.md](../../workflows/new-feature.md) and [../../prompts/architecture-review.md](../../prompts/architecture-review.md).
