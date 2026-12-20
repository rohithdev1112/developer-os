# Context Compression & Lossless Checkpoint Strategy

> **Authority:** Inherits [../../AGENTS.md](../../AGENTS.md) and [./context-loading-strategy.md](./context-loading-strategy.md).  
> **Scope:** When and how to compact long AI sessions without losing invariants, decisions, verified state, exact file paths, or ruled-out hypotheses.  
> **Companion Specs:** [./session-handoff-workflow.md](./session-handoff-workflow.md) · [./long-term-memory-strategy.md](./long-term-memory-strategy.md)

---

## 1. When to Compact (Mandatory Triggers)

Trigger compaction **before** reasoning degrades — never wait for hard truncation:

| Trigger | Signal | Action |
|---|---|---|
| **Window threshold** | ≥55–65% budget (per [./context-loading-strategy.md](./context-loading-strategy.md)) | Emit checkpoint, drop raw exploratory logs |
| **Phase boundary** | Transitioning Discover → Design → Implement → Harden → Verify | Summarize completed phase into durable facts |
| **Log bloat** | >3 verbose test/build/search outputs sitting in context | Retain exit code, failure signature, and `file:line`; discard boilerplate |
| **Agent switch / quota** | Preparing failover or review delegation | Emit checkpoint + populate [../../.ai/memory/templates/session-handoff-template.md](../../.ai/memory/templates/session-handoff-template.md) |
| **Quality drift symptom** | Re-asking settled questions, repeating failed patch, citing wrong file path, ignoring Tier 0 rule | **Immediate halt**, compact against actual `git diff` + `git status`, re-anchor Tier 0 |

---

## 2. Retention vs Eviction Rules (Lossless Core)

| **MUST Preserve (Verbatim / Exact)** | **SHOULD Evict (Drop Safely)** |
|---|---|
| Exact file paths, line ranges, symbol names, branch & commit SHA | Verbose directory listings already distilled to target paths |
| Active invariants, ADR IDs, security/tenant constraints, non-goals | Raw successful test suite boilerplate (keep command + counts + exit code) |
| Verified completed edits vs uncommitted diffs (`git diff --stat`) | Superseded drafts, abandoned code snippets, repeated reads of unchanged files |
| Failing test/error signatures + **ruled-out hypotheses** (prevents loops) | Conversational pleasantries, redundant recaps, stale exploratory dead ends |
| Open decisions, unverified gaps, exact next 1–3 atomic actions | Large JSON/SQL dumps once schema/row anomaly is distilled |
| Secret/PII-free excerpts only (redact tokens/credentials before checkpointing) | Raw `.env`, auth headers, customer payloads, stack locals containing secrets |

---

## 3. Canonical Lossless Checkpoint Schema

Use this provider-agnostic schema (YAML or Markdown equivalent) for mid-session compaction and pre-handoff snapshots:

```yaml
checkpoint:
  schema_version: "1.0"
  timestamp_utc: "YYYY-MM-DDTHH:MMZ"
  repo_state:
    branch: "<branch-name>"
    base_commit: "<short-sha>"
    working_tree: "clean | dirty"
    modified_files: ["path/to/file.ts"]
  task:
    id: "<ticket-or-slice-id>"
    objective: "<1-2 sentence outcome>"
    phase: "discover | design | implement | harden | verify | review"
    non_goals: ["<explicitly out of scope>"]
  active_invariants:
    - "<ADR / security / tenant / money rule that MUST remain true>"
  verified_facts:
    - fact: "<concrete finding>"
      evidence: "<file:line or command exit code>"
  ruled_out_hypotheses:
    - hypothesis: "<tried/checked>"
      why_rejected: "<exact evidence>"
  decisions_made:
    - decision: "<choice>"
      rationale: "<brief tradeoff>"
  verification_ledger:
    passed: ["<cmd> -> exit 0 (<summary>)"]
    failed: ["<cmd> -> exit <code> (<first error signature>)"]
    not_run: ["<cmd / manual check pending>"]
  open_risks_or_questions:
    - "<ambiguity, waiver needed, or blocker>"
  next_exact_steps:
    - "1. <concrete atomic action>"
    - "2. <verification command>"
```

---

## 4. Diff-Only Window Technique

During implementation, review, and debugging phases, replace full-file histories with **diff-only windows**:
1. Capture `git status --short` and `git diff --stat` to anchor exact scope.
2. Load only changed hunks plus ±15–30 lines of enclosing contract/function signature when verifying correctness.
3. Re-read a full file **only** when modifying distant invariants, concurrency locks, or file-level exports.
4. Pair every diff window with the active verification ledger (`passed` / `failed` / `not_run`) so no edit is falsely assumed verified.

---

## 5. Post-Compaction Anti-Drift Check (`MUST`)

Immediately after compacting or resuming from a checkpoint:
1. Re-anchor **Tier 0** ([../../AGENTS.md](../../AGENTS.md)) — never rely on a summarized copy of security rules.
2. Confirm `branch`, `HEAD` SHA, and `git status --short` match `repo_state`; if drifted, **disk state wins over checkpoint prose**.
3. Re-check `ruled_out_hypotheses` before proposing the next fix.
4. Never summarize an unverified assumption as a `verified_fact`.

---

## 6. Verification Gate

- Checkpoint validates cleanly against the required fields in Section 3.
- Zero secrets, tokens, or unredacted PII present in any compacted summary.
- Disk state (`git status`, `git diff`) matches checkpoint claims before resuming edits.

---

## 7. Cross-References

- Progressive loading tiers: [./context-loading-strategy.md](./context-loading-strategy.md)
- Cross-tool handoff protocol: [./session-handoff-workflow.md](./session-handoff-workflow.md)
- Handoff template: [../../.ai/memory/templates/session-handoff-template.md](../../.ai/memory/templates/session-handoff-template.md)
- Durable memory rules: [./long-term-memory-strategy.md](./long-term-memory-strategy.md)
- Secret hygiene: [../../.ai/security/secrets.md](../../.ai/security/secrets.md)
