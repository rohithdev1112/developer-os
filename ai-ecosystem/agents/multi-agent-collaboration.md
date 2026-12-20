# Multi-Agent Collaboration Specification

> **Authority:** Inherits [../../AGENTS.md](../../AGENTS.md) and [./provider-abstraction.md](./provider-abstraction.md).  
> **Scope:** Safe parallel and staged collaboration across multiple AI agents — strict directory partitioning, planner/implementer/reviewer separation, single-writer invariants, and merge/conflict verification.  
> **Companion Specs:** [./task-decomposition-workflows.md](./task-decomposition-workflows.md) · [./session-handoff-workflow.md](./session-handoff-workflow.md) · [./ai-review-workflow.md](./ai-review-workflow.md)

---

## 1. Core Collaboration Model

Parallelism only accelerates delivery when **write scopes are strictly disjoint** and **roles are cleanly separated**. Shared-file concurrent edits destroy context, introduce subtle semantic regressions, and waste tokens resolving merge chaos.

```mermaid
flowchart TB
    Planner["Planner / Orchestrator (Read-Only + Contract Spec)"]
    Planner --> I1["Implementer A (Isolated Slice / Dir Partition A)"]
    Planner --> I2["Implementer B (Isolated Slice / Dir Partition B)"]
    Planner --> I3["Docs / Test Specialist (Disjoint Partition C)"]
    I1 --> Gate["Integration & Conflict Verification Gate (Coordinator)"]
    I2 --> Gate
    I3 --> Gate
    Gate --> Reviewer["Independent Reviewer (Read-Only, Different Model Family)"]
    Reviewer -- "APPROVE" --> Merge["Merge / Final Report"]
    Reviewer -- "CHANGES / BLOCK" --> Planner
```

---

## 2. Role Separation Matrix

| Role | Write Scope | Allowed Actions | Forbidden Actions |
|---|---|---|---|
| **Planner / Coordinator** | Plan / handoff / ADR docs (or shared interface contract first) | Decompose epic, freeze API/DB contracts, assign disjoint partitions, integrate & verify final checks | Implementing inside partitioned dirs concurrently with workers; self-approving `Critical` PRs |
| **Implementer** | **Strict assigned directory/file allowlist** (or isolated branch/worktree) | Read repo context, edit strictly within owned slice, run scoped tests/lint/typecheck | Editing files outside assigned partition, modifying shared lockfiles/CI without coordinator approval, weakening rules |
| **QA / Test Specialist** | Assigned test directories / verification scripts | Author edge-case, authz, cross-tenant, and regression tests | Editing production logic silently to force tests green |
| **Independent Reviewer** | **Read-only** | Audit combined `git diff` against [../../.ai/reviews/pr-review.md](../../.ai/reviews/pr-review.md) and domain rubrics; issue severity-graded verdict | Editing the PR under review directly (findings return to Implementer) |
| **Docs / Link Auditor** | Assigned docs directory only | Sync documentation, verify relative links, detect drift | Changing runtime code or inventing undocumented behavior |

---

## 3. Strict Partitioning & Single-Writer Rules (`MUST`)

1. **Disjoint Write Partitions.** Every parallel agent MUST receive an explicit directory/file allowlist **and** explicit forbidden list ("Do NOT touch any file outside `<dir>`"). Two agents MUST NOT write to the same file or barrel/index file concurrently.
2. **Contract-First Sequencing.** When Slice A and Slice B share types, OpenAPI specs, events, or DB schemas, the Coordinator MUST freeze and land the shared contract **before** fanning out Implementers A and B.
3. **High-Contention Serial Ownership.** Central files (`package.json`, `pnpm-lock.yaml`, `composer.lock`, root `README.md`, router registries, DB migration sequence numbers, CI workflows) MUST have **exactly one writer** (typically the Coordinator) or be executed strictly sequentially.
4. **Workspace Isolation for Concurrent Builds.** When parallel agents edit and run build/test commands in the same repository, use separate git branches/worktrees (or isolated workspaces) so intermediate dirty state cannot corrupt sibling test runs.
5. **No Duplicate Prose Across Partitions.** Parallel spec/doc agents MUST cross-link to canonical files rather than restating shared rules locally.

---

## 4. Parallel Fan-Out & Merge Verification Protocol

### Step 1 — Pre-Fan-Out Brief (Required Fields)
Every delegated task brief MUST contain:
- Exact objective and verifiable done condition (e.g., exact file count, test pass criteria, zero broken links).
- Owned write path(s) and explicit `Do NOT modify` boundaries.
- Shared contracts/ADRs to obey (links, not pasted walls of text).
- Required return format (files touched, exact verification commands/results, open blockers/risks).

### Step 2 — Independent Execution
- Workers report completion or blockers explicitly to the Coordinator — no silent assumptions, no polling loops, no modifying sibling partitions.
- If a worker discovers a missing change required in a sibling partition, it **stops** and reports the exact contract gap to the Coordinator rather than crossing the boundary.

### Step 3 — Integration & Conflict Verification Gate (Coordinator)
After all workers finish, **before** declaring completion:
1. Run `git status --short` and `git diff --stat` to confirm **only** authorized paths changed and zero unintended overwrites occurred.
2. Resolve any cross-partition semantic conflicts (duplicate exports, naming drift, missing cross-links, stale index tables).
3. Run repository-wide deterministic checks once over the integrated tree:
   - Lint, typecheck, unit/integration tests, build ([../../automation/scripts/README.md](../../automation/scripts/README.md)).
   - Secret scan ([../../scripts/check-secrets.ps1](../../scripts/check-secrets.ps1)) and repo validator ([../../scripts/validate-repo.mjs](../../scripts/validate-repo.mjs)).
4. Route combined diff to an **Independent Reviewer** (distinct model family for `High`/`Critical` work) via [./ai-review-workflow.md](./ai-review-workflow.md).

---

## 5. Graceful Fallback When Tool Lacks Subagents

Agents with `Subagents = None` (e.g., Aider, Continue.dev) MUST execute the same roles **sequentially** using clean session boundaries and [./session-handoff-workflow.md](./session-handoff-workflow.md):
1. Session 1: Planner outputs frozen contract & slice list.
2. Session 2: Implementer executes Slice A only + verifies.
3. Session 3: Implementer executes Slice B only + verifies.
4. Session 4: Different agent/model performs Independent Review.

---

## 6. Verification Gate

- Zero overlapping writes between concurrent agents.
- Shared contracts frozen before parallel fan-out.
- Integrated diff verified end-to-end by Coordinator + independent reviewer where required.

---

## 7. Cross-References

- Atomic slice sizing: [./task-decomposition-workflows.md](./task-decomposition-workflows.md)
- Agent capabilities (native subagents vs modes): [./capability-matrix.md](./capability-matrix.md)
- Handoff protocol: [./session-handoff-workflow.md](./session-handoff-workflow.md)
- Independent review protocol: [./ai-review-workflow.md](./ai-review-workflow.md)
- Existing role specs: [../../.ai/agents/architect.md](../../.ai/agents/architect.md) · [../../.ai/agents/reviewer.md](../../.ai/agents/reviewer.md) · [../../.ai/agents/security.md](../../.ai/agents/security.md)
