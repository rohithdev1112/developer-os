# Independent AI Review Workflow (Cross-Agent / Cross-Model)

> **Authority:** Inherits [../../AGENTS.md](../../AGENTS.md) and **delegates rubric rules to** [../../.ai/reviews/pr-review.md](../../.ai/reviews/pr-review.md).  
> **Scope:** Running independent, bias-free PR and diff reviews using a separate agent session (and distinct model family for `High`/`Critical` work). Zero rubric duplication — apply canonical rubrics directly.  
> **Companion Specs:** [./agent-selection-guide.md](./agent-selection-guide.md) · [./multi-agent-collaboration.md](./multi-agent-collaboration.md) · [./ai-architecture-workflow.md](./ai-architecture-workflow.md)

---

## 1. Independence Invariants (`MUST`)

1. **Author ≠ Reviewer Session:** Never ask the same conversation thread that wrote a diff to declare its own work safe. Run review in a **fresh, read-only context** primed with the diff, base contract, and rubric only.
2. **Cross-Model Diversity for High/Critical Risk:** For auth, RBAC/ABAC, multi-tenant RLS, billing/double-entry ledgers, cryptography, payments, webhooks, or DB migrations, assign a **different underlying model family** from the author (e.g., Claude Code ↔ Gemini ↔ OpenAI Codex CLI).
3. **Blind Framing:** Do NOT pass the author's persuasive self-justification ("all edge cases are handled") into the reviewer prompt. Supply only: ticket/objective, `git diff`, affected full files/contracts, and executable verification output.
4. **Read-Only Reviewer:** The reviewer MUST emit structured findings — it MUST NOT silently edit the branch under review.

---

## 2. Review Execution Loop

```mermaid
flowchart LR
    Diff["Freeze Diff + Verification Output"] --> Route["Route Domain Rubrics"]
    Route --> Ind["Assign Fresh Cross-Model Reviewer"]
    Ind --> Audit["Execute pr-review.md + Domain Rubrics"]
    Audit --> Verdict{"Verdict"}
    Verdict -- "APPROVE" --> Merge["Ready for Human Merge Gate"]
    Verdict -- "REQUEST_CHANGES / BLOCK" --> Fix["Author Fixes Root Cause + Adds Tests"]
    Fix --> ReRev["Targeted Re-Review (max 2 loops → human)"]
```

1. **Prepare Review Packet:** `git diff <base>...HEAD`, `git status --short`, task acceptance criteria, touched contracts/migrations, and exact test/lint/typecheck/build command outputs (note gaps honestly).
2. **Select Canonical Rubrics:** Apply [../../.ai/reviews/pr-review.md](../../.ai/reviews/pr-review.md) universally **plus** every matching rubric routed in its Section 3 (`security-review.md`, `architecture-review.md`, `database-review.md`, `performance.md`, `frontend-ui-review.md`, `react-native-review.md`, `php-review.md`, `three-d-review.md`).
3. **Emit Findings Using Canonical Format:** Follow [../../.ai/reviews/pr-review.md](../../.ai/reviews/pr-review.md) Section 4 strictly (`Verdict`, `Scope & Checks Run`, `Findings` sorted `BLOCKER` → `HIGH` → `MEDIUM` → `LOW` → `NIT` with `file:line`, exploit/failure scenario, evidence, and exact fix, plus `Test & Rollout Gaps`).
4. **Ground Every Finding (`MUST`).** A reviewer MUST cite an actual `file:line` and trace a concrete execution/exploit path. Reject speculative style nits or unverified hypotheticals as `BLOCKER`/`HIGH`.
5. **Re-Review Loop Cap:** After fixes, re-review the **new delta + previously flagged lines**. Cap automated author↔reviewer ping-pong at **2 cycles**; unresolved disagreements escalate to a human owner.

---

## 3. Severity & Merge Gate Enforcement

Use the exact severity definitions and merge policy defined in [../../.ai/reviews/pr-review.md](../../.ai/reviews/pr-review.md) Section 1:
- `BLOCKER` or unresolved `HIGH` → **mandatory block** (AI reviewer cannot issue a waiver; waivers require a human ADR per [../../.ai/standards/base-contract.md](../../.ai/standards/base-contract.md)).
- AI `APPROVE` **never replaces** mandatory CI checks or human code-owner approval for production/security-sensitive merges.

---

## 4. Verification Gate

- Reviewer model/session is independent from authoring session (and distinct model family for `High`/`Critical`).
- Output adheres verbatim to [../../.ai/reviews/pr-review.md](../../.ai/reviews/pr-review.md) Section 4.
- Every finding includes verified `file:line` evidence and concrete remediation.

---

## 5. Cross-References

- Canonical universal rubric: [../../.ai/reviews/pr-review.md](../../.ai/reviews/pr-review.md)
- Specialized rubrics: [../../.ai/reviews/security-review.md](../../.ai/reviews/security-review.md) · [../../.ai/reviews/database-review.md](../../.ai/reviews/database-review.md) · [../../.ai/reviews/architecture-review.md](../../.ai/reviews/architecture-review.md) · [../../.ai/reviews/performance.md](../../.ai/reviews/performance.md)
- Code review workflow: [../../.ai/workflows/code-review.md](../../.ai/workflows/code-review.md)
- Selection matrix (independence column): [./agent-selection-guide.md](./agent-selection-guide.md)
- Multi-agent role separation: [./multi-agent-collaboration.md](./multi-agent-collaboration.md)
