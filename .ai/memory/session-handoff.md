# Memory: Session Handoff Template & Protocol

> **Purpose:** Compact structured state transfer when handing work across AI sessions, subagents, or engineers so context stays accurate without hallucinating progress.

---

## Handoff Rules (`MUST`)

1. **Report facts only:** Never mark a task, test, or migration "done" unless executed and observed in this session.
2. **List exact file paths** modified, created, or deleted — include line references for unresolved issues.
3. **Preserve open risks:** Explicitly note failing tests, unverified edge cases, env dependencies, or pending ADRs.
4. **Never paste secrets or PII** into handoff notes (redact tokens, connection strings, personal emails, keys).

---

## Template

```markdown
## Session Handoff — <Task / Ticket ID>

- **Date / Branch:** YYYY-MM-DD | `<type>/<ticket>-<slug>`
- **Goal:** <1–2 sentence objective>
- **Status:** `IN_PROGRESS` | `BLOCKED` | `READY_FOR_REVIEW` | `COMPLETE`

### Completed & Verified
- `<path/to/file>` — <concise change summary>

### Verification Commands Run
- `<command>` → `PASS` / `FAIL (<summary>)`

### Decisions Made (Non-Obvious)
- <Decision + brief rationale + ADR link if applicable>

### Remaining Work / Exact Next Step
1. <Concrete actionable next step with file path>

### Open Risks / Blockers / Unverified Paths
- <e.g., PostgreSQL integration test not run locally because Docker was stopped>
```

---

## Current Repository State (Baseline)
- `developer-os` holds the canonical AI engineering brain, rules, memory, skills, contexts, and stack blueprints.
- Always run `node ./scripts/validate-repo.mjs` after structural edits to verify link and JSON integrity.
