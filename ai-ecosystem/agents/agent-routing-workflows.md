# Agent Routing & Escalation Workflows

> **Authority:** Inherits [../../AGENTS.md](../../AGENTS.md) and [./agent-selection-guide.md](./agent-selection-guide.md).  
> **Scope:** Deterministic routing, retry caps, anti-thrashing circuit breakers, quota/outage failover, and human escalation loops across all supported agents.  
> **Companion Specs:** [./session-handoff-workflow.md](./session-handoff-workflow.md) · [./context-compression-strategy.md](./context-compression-strategy.md) · [./multi-agent-collaboration.md](./multi-agent-collaboration.md)

---

## 1. Deterministic Routing State Machine

```mermaid
flowchart TD
    Start["Incoming Task"] --> Classify["Classify Risk · Scope · Privacy · Capabilities"]
    Classify --> PrivacyGate{"Restricted / Air-Gapped?"}
    PrivacyGate -- "Yes" --> LocalRoute["Route to Offline-Native Agent (Continue / Aider / Roo / Cline local)"]
    PrivacyGate -- "No" --> ScopeGate{"Exceeds Single Slice?"}
    ScopeGate -- "Yes" --> Decompose["Task Decomposition (atomic vertical slices)"]
    Decompose --> Primary["Select Primary Agent"]
    ScopeGate -- "No" --> Primary
    LocalRoute --> Exec["Execute With Tiered Context + Gate Checks"]
    Primary --> Exec
    Exec --> Outcome{"Result Status"}
    Outcome -- "PASS (tests/lint/type/build green)" --> Review["Independent Review (if High/Critical)"]
    Outcome -- "QUOTA / OUTAGE" --> Failover["Create Handoff → Swap Fallback Agent"]
    Outcome -- "CONTEXT_PRESSURE" --> Compact["Checkpoint & Compress Context"]
    Outcome -- "FAILED_ATTEMPT (count < 2)" --> Refine["Narrow Hypothesis & Retry"]
    Outcome -- "THRASHING (count >= 2) / BLOCKED" --> Escalate["Escalate Tier or Human Decision"]
    Compact --> Exec
    Refine --> Exec
    Failover --> Exec
    Review -- "APPROVE" --> Done["Complete & Record Durable Decisions"]
    Review -- "CHANGES / BLOCK" --> Exec
```

---

## 2. Routing Triggers & Deterministic Actions

| Condition / Signal | Threshold | Mandatory Action | Max Retries |
|---|---|---|---|
| **Transient API / network error** | HTTP 429/5xx / timeout | Exponential backoff with jitter inside same agent | 2 |
| **Hard quota hit / vendor outage** | Sustained 429 / billing / service down | Write lossless checkpoint per [./session-handoff-workflow.md](./session-handoff-workflow.md); switch to next fallback in [./agent-selection-guide.md](./agent-selection-guide.md) | 1 swap per vendor |
| **Context pressure** | ≥65% window OR noticeable rule drop / symbol forgetting | Execute [./context-compression-strategy.md](./context-compression-strategy.md) checkpoint before continuing | N/A (always allowed) |
| **Repeated failing patch (thrashing)** | 2 consecutive failed edits/tests with same root hypothesis | **Stop patching.** Escalate to higher-capability agent OR reset via [./ai-debugging-workflow.md](./ai-debugging-workflow.md) | 2 attempts max |
| **Scope drift detected** | Edits spill outside planned files/boundaries | Freeze branch, revert speculative hunks, re-run [./task-decomposition-workflows.md](./task-decomposition-workflows.md) | 0 (immediate stop) |
| **Security / tenant / money invariant conflict** | Missing authz, secret exposure, floating-point money, irreversible DDL | **Fail closed.** Halt automation, log finding, escalate to human security/architecture owner | 0 (no silent bypass) |
| **Conflicting requirements / missing credentials** | Ambiguous business rule, missing API key, legal/tax choice | Ask concise blocking question per [../../AGENTS.md](../../AGENTS.md) Section 8 | 0 |
| **Permission / sandbox denial** | Blocked write/network/MCP scope | Do NOT bypass sandbox or access control; report block cleanly and request authorized path | 0 |

---

## 3. Escalation Ladder

1. **Level 1 — Automated Tooling (Non-AI):** Run formatter, linter, codemod, or deterministic script ([../../automation/scripts/README.md](../../automation/scripts/README.md)) before burning agent loops.
2. **Level 2 — Fast Local / IDE Agent:** `S`/`M` context agents for bounded micro-edits, UI tweaks, and single-file tests.
3. **Level 3 — Primary Engineering Agent:** `L`/`XL` capable agent (Claude Code / Gemini / Codex CLI / Copilot Agent) for vertical slices, debugging, and refactors.
4. **Level 4 — Cross-Model Independent Specialist:** Second vendor model family for `High`/`Critical` review, stuck bugs after 2 failed attempts, or adversarial RFC critique.
5. **Level 5 — Human Owner:** Required for business/tax/compliance ambiguity, secret/credential provisioning, prod destructive operations, waiver ADRs, and unresolved deadlocks after Level 4.

---

## 4. Safe Agent Failover Rules

1. **Never Abandon Dirty State Silently (`MUST`).** Before switching agents, capture `git status --short`, current branch/SHA, failing test command output, and ruled-out hypotheses in the handoff file.
2. **Preserve Precedence & Security Controls (`MUST`).** Failover to a simpler agent MUST NOT weaken validation, authz, tenant scoping, or CI gates.
3. **Do Not Ping-Pong Indefinitely (`MUST`).** Cap cross-agent ping-pong on the same blocker at **2 hops**. After 2 cross-agent failures, escalate to Level 5 (human owner) with a compact evidence summary.
4. **Record Fallback Cause (`SHOULD`).** Note `reason: quota | outage | context | thrashing | privacy | review_diversity` in the handoff or PR description to improve future routing calibration.

---

## 5. Verification Gate

- Every task termination lands in a defined terminal state: `DONE`, `BLOCKED_HUMAN`, `DEFERRED_TICKET`, or `ROLLED_BACK`.
- Zero unrecorded retries beyond the 2-attempt thrashing cap or 2-hop cross-agent cap.
- Sandbox/permission/privacy denials never trigger unauthorized workarounds.

---

## 6. Cross-References

- Agent selection & fallbacks: [./agent-selection-guide.md](./agent-selection-guide.md)
- Cross-tool handoff workflow: [./session-handoff-workflow.md](./session-handoff-workflow.md)
- Context compaction: [./context-compression-strategy.md](./context-compression-strategy.md)
- Root-cause debugging loop: [./ai-debugging-workflow.md](./ai-debugging-workflow.md)
- Independent review: [./ai-review-workflow.md](./ai-review-workflow.md)
