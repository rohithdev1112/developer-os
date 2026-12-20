# AI Refactoring Workflow (Characterization-Test-First Loop)

> **Authority:** Inherits [../../AGENTS.md](../../AGENTS.md) and **executes the canonical phases in** [../../.ai/workflows/refactoring.md](../../.ai/workflows/refactoring.md).  
> **Scope:** Controlling AI agents during structural refactoring so observable behavior never drifts — characterization tests first, atomic green commits, strict bug-separation gate, and equivalence verification.  
> **Companion Specs:** [./task-decomposition-workflows.md](./task-decomposition-workflows.md) · [./prompt-chaining-workflows.md](./prompt-chaining-workflows.md) · [./ai-review-workflow.md](./ai-review-workflow.md)

---

## 1. Core Constraint: Behavior Preservation (`MUST`)

An AI agent executing a refactoring task MUST treat **every observable contract** (public signatures, serialized JSON shapes, HTTP status/RFC 9457 payloads, DB side effects, event names, log keys, error codes) as **frozen**. Refactoring mixed with opportunistic bug fixes or "improvements" makes regressions impossible to isolate.

---

## 2. Phase-by-Phase AI Execution Controls

Map every refactoring run to Phases 1–4 of [../../.ai/workflows/refactoring.md](../../.ai/workflows/refactoring.md):

| Phase ([refactoring.md](../../.ai/workflows/refactoring.md)) | AI Agent Execution Contract | Hard Abort / Split Trigger |
|---|---|---|
| **1. Characterize First** | Inventory all callers (including dynamic imports, queues, cron, webhooks, exports). Run baseline tests; if thin, **add characterization tests locking current behavior** and confirm green *before* editing production code. | Discovers actual bug or security flaw → log separately; do NOT mix into refactor (escalate immediately if `BLOCKER` security issue) |
| **2. Plan Incremental Steps** | Produce an ordered list of small, reversible, single-purpose moves (Strangler Fig, Branch by Abstraction, Extract/Inline/Move). Declare explicit non-goals and rollback point per step. | Plan touches >10 files without intermediate green checkpoints → re-slice per [./task-decomposition-workflows.md](./task-decomposition-workflows.md) |
| **3. Execute Atomic Green Steps** | Apply **one** structural transformation at a time. Run targeted tests + typecheck/static analysis after *every* step. Keep compatibility shims only while callers migrate. | Characterization test turns red → **revert the step** immediately; do NOT weaken or rewrite the characterization test to pass |
| **4. Equivalence & Cleanup** | Compare OpenAPI/DTO diff, SQL query count (no accidental N+1), error payloads, and bundle size. Remove dead code/shims once search confirms zero callers. Run full CI gates and inspect `git diff --stat`. | Unexplained diff in API schema, SQL count, or exported types → stop and investigate before merge |

---

## 3. Refactoring Safety Rules for AI Agents

1. **Never Edit Tests & Production Behavior Together (`MUST`).** During structural steps, existing + characterization tests MUST pass **unchanged** (except mechanical import path updates explicitly required by a file move).
2. **Respect Clean Architecture Direction (`MUST`).** Moves MUST preserve inward dependency direction (`Adapters → Application → Domain`); never introduce circular imports to "make extraction compile."
3. **One PR Class at a Time (`SHOULD`).** Do not combine formatting sweeps, dependency upgrades, or feature additions with structural refactors.
4. **Tool Selection Fit (`SHOULD`).** Prefer diff-first CLI agents (e.g., Aider, Codex CLI, Claude Code) for tight surgical moves, and `XL`-context agents (Gemini) for repo-wide caller inventory prior to planning ([./agent-selection-guide.md](./agent-selection-guide.md)).
5. **No Parallel Shared-Caller Moves (`MUST`).** Do not split one module rename across concurrent agents modifying overlapping callers ([./multi-agent-collaboration.md](./multi-agent-collaboration.md)).

---

## 4. Verification Gate

- Baseline + characterization tests green **before** refactoring and green **unchanged** after.
- Every intermediate step compiled and passed tests cleanly.
- Zero new `any`, `@ts-ignore`, circular dependencies, unused exports, or N+1 query regressions.
- Independent review confirms zero unintended behavioral changes via [./ai-review-workflow.md](./ai-review-workflow.md).

---

## 5. Cross-References

- Canonical refactoring workflow: [../../.ai/workflows/refactoring.md](../../.ai/workflows/refactoring.md)
- Refactor module prompt: [../../.ai/prompts/refactor-module.md](../../.ai/prompts/refactor-module.md) · [../../.ai/prompts/php-refactor.md](../../.ai/prompts/php-refactor.md)
- PR review rubric: [../../.ai/reviews/pr-review.md](../../.ai/reviews/pr-review.md)
- Performance review rubric: [../../.ai/reviews/performance.md](../../.ai/reviews/performance.md)
- Atomic sizing: [./task-decomposition-workflows.md](./task-decomposition-workflows.md)
