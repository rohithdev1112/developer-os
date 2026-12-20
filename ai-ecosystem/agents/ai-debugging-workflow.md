# AI Debugging Workflow (Reproduction-First Root-Cause Loop)

> **Authority:** Inherits [../../AGENTS.md](../../AGENTS.md) and **executes the canonical phases in** [../../.ai/workflows/bug-fix.md](../../.ai/workflows/bug-fix.md).  
> **Scope:** Operationalizing AI agents for disciplined, anti-thrashing debugging — deterministic reproduction, evidence ledger, hypothesis testing, fail-before/pass-after regression proof, and escalation caps.  
> **Companion Specs:** [./agent-routing-workflows.md](./agent-routing-workflows.md) · [./context-compression-strategy.md](./context-compression-strategy.md) · [./ai-review-workflow.md](./ai-review-workflow.md)

---

## 1. Anti-Thrashing Discipline (`MUST NOT`)

AI agents frequently fall into "shotgun debugging" — guessing patches without reproducing, adding speculative null guards, swallowing exceptions, or patching symptoms across multiple files. This workflow enforces **evidence before edits** at every step of [../../.ai/workflows/bug-fix.md](../../.ai/workflows/bug-fix.md).

---

## 2. Five-Phase Agent Debugging Loop

Follow Phases 1–5 of [../../.ai/workflows/bug-fix.md](../../.ai/workflows/bug-fix.md) with these AI-specific execution controls:

| Phase ([bug-fix.md](../../.ai/workflows/bug-fix.md)) | Mandatory AI Agent Control | Stop / Escalate Trigger |
|---|---|---|
| **1. Reproduce & Isolate** | Capture exact sanitized error, `traceId`, repro command, and `git log` / `git blame` clues. Record **no edits yet**. | Active `SEV-1` / security / cross-tenant / money leak → immediately escalate to [../../.ai/workflows/incident-response.md](../../.ai/workflows/incident-response.md) / [../../.ai/workflows/hotfix.md](../../.ai/workflows/hotfix.md) |
| **2. Root-Cause Analysis (5 Whys)** | Maintain an **Hypothesis Evidence Ledger** (below). Test predictions with read-only inspection/logs before touching production code. Scan repo for the same bug class. | Cannot isolate cause after reading full call chain + DB constraints → ask human for missing runtime/env data |
| **3. Failing Regression Test First** | Write the smallest deterministic test at the lowest valid layer (real DB for SQL/RLS bugs). Run it and **record its exact failing output**. | Test passes immediately before fix → repro is wrong; halt and revisit Phase 1 |
| **4. Minimal Surgical Fix** | Apply one targeted root-cause patch per hypothesis. Zero unrelated refactors, zero `catch {}` swallowers, zero `@ts-ignore`/`any` suppressions. | **2 consecutive failed fix attempts** → STOP patching, compact ruled-out hypotheses, escalate per [./agent-routing-workflows.md](./agent-routing-workflows.md) |
| **5. Verify & Review** | Confirm regression test **PASSES**, run affected suite + lint + typecheck + build, inspect `git diff`, assess historical data backfill separately. | Any unverified gap or corrupted prod rows → disclose explicitly; never auto-mutate prod data |

---

## 3. Hypothesis Evidence Ledger (Schema)

Maintain this compact table in the session (and copy into checkpoints/handoffs per [./context-compression-strategy.md](./context-compression-strategy.md)):

| # | Hypothesis | Prediction (If True) | Evidence Command / File:Line | Status |
|---|---|---|---|---|
| `H1` | `<suspected root cause>` | `<observable signal>` | `<cmd output or file:line>` | `OPEN | CONFIRMED | REJECTED` |

> **Single-Hypothesis Rule (`MUST`).** Test or patch **one** hypothesis at a time. Combining 3 speculative edits hides which change worked and leaves dead defensive code behind.

---

## 4. Escalation & Fresh-Eyes Reset

When stuck after **2 failed patch attempts**:
1. Revert speculative unverified edits back to clean baseline (keep the verified failing regression test!).
2. Populate [../../.ai/memory/templates/session-handoff-template.md](../../.ai/memory/templates/session-handoff-template.md) including the full **Hypothesis Evidence Ledger** so the next agent does not repeat rejected paths.
3. Escalate to an independent higher-reasoning agent / different model family (or human owner if env/data access is missing).

---

## 5. Verification Gate

- Exact failing-before and passing-after regression test outputs recorded.
- Root cause explained in PR/handoff (not "fixed null crash").
- Sibling call sites checked for identical bug class.
- Zero leftover debug logs, temporary breakpoints, or weakened assertions.

---

## 6. Cross-References

- Canonical bug-fix workflow: [../../.ai/workflows/bug-fix.md](../../.ai/workflows/bug-fix.md)
- Root-cause prompts: [../../.ai/prompts/debugging-root-cause.md](../../.ai/prompts/debugging-root-cause.md) · [../../.ai/prompts/fix-bug.md](../../.ai/prompts/fix-bug.md)
- Incident / hotfix escalation: [../../.ai/workflows/incident-response.md](../../.ai/workflows/incident-response.md) · [../../.ai/workflows/hotfix.md](../../.ai/workflows/hotfix.md)
- Routing & retry caps: [./agent-routing-workflows.md](./agent-routing-workflows.md)
- Review gate: [./ai-review-workflow.md](./ai-review-workflow.md)
