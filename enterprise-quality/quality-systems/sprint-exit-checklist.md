# Sprint Exit Checklist

> **Type:** Mandatory Definition-of-Done & Sprint Closure Verification  
> **Base Contract:** [AGENTS.md](../../AGENTS.md) · [testing-standards.md](../../.ai/standards/testing-standards.md) · [pull-request-standards.md](../../.ai/standards/pull-request-standards.md)  
> **Companions:** [engineering-quality-gates.md](./engineering-quality-gates.md) · [estimation-guide.md](./estimation-guide.md) · [bug-severity-matrix.md](./bug-severity-matrix.md) · [documentation-gates.md](./documentation-gates.md)

---

## 1. Story-Level Definition of Done (Per Backlog Item) `[BLOCKER]`

- [ ] All acceptance criteria verified empirically against running code (zero partial/stub implementations).
- [ ] All code merged to protected default branch with required CI checks passing and code-owner approval recorded.
- [ ] Unit, real-DB integration, negative authz/tenant-isolation, and required E2E/regression tests passing with coverage thresholds met.
- [ ] [security-gates.md](./security-gates.md) (`SEC-G1`–`SEC-G3`) passed; zero new Critical/High findings or unapproved waivers.
- [ ] [performance-gates.md](./performance-gates.md) and [accessibility-gates.md](./accessibility-gates.md) passed for affected UI/API surfaces.
- [ ] All four UI states handled (loading, empty, error, success) where UI changed.
- [ ] Feature flags default-safe and documented with removal ticket if temporary.
- [ ] Telemetry (logs/metrics/traces) added with zero PII or secret leakage.
- [ ] Affected docs, `.env.example`, OpenAPI spec, ADR, or runbook updated in the same PR.

## 2. Sprint-Level Quality & Defect Verification `[BLOCKER]`

- [ ] Zero unresolved `S1` or `S2` defects introduced during sprint (per [bug-severity-matrix.md](./bug-severity-matrix.md)).
- [ ] Every closed bug includes a verified regression test.
- [ ] Staging environment reflects current default branch commit cleanly with passing smoke suite.
- [ ] Any database migrations merged during sprint are expand-phase safe and tested on staging parity data.
- [ ] Quarantined flaky tests either fixed or assigned with `< 48h` remaining SLA.
- [ ] Zero expiring `[HIGH]`/`[STANDARD]` waivers left unaddressed past deadline.

## 3. Debt, Risk & Scope Closure `[HIGH]`

- [ ] Planned `15–20%` technical debt / maintenance quota executed and verified (per [technical-debt-checklist.md](./technical-debt-checklist.md)).
- [ ] Incomplete carryover stories explicitly documented with blocker cause, remaining estimate, and re-sliced if `>= 8`.
- [ ] New risks discovered during sprint logged in risk register (per [risk-assessment-matrix.md](./risk-assessment-matrix.md)).
- [ ] Release candidate or `CHANGELOG.md` draft updated if sprint closes a release milestone.
- [ ] AI-assisted PRs audited under [ai-review-workflow.md](../../ai-ecosystem/agents/ai-review-workflow.md) and memory/handoff updated per [session-handoff-workflow.md](../../ai-ecosystem/agents/session-handoff-workflow.md).

## 4. Ceremony, Metrics & Stakeholder Readiness `[STANDARD]`

- [ ] Sprint review increment demonstrable from live staging build (not local machine).
- [ ] Velocity, forecast predictability (`Completed / Committed`), defect escape count, and WIP metrics recorded.
- [ ] Retrospective completed with `<= 3` concrete, owned, time-boxed improvement actions.
- [ ] Next sprint backlog meets Definition of Ready (`<= 5` point slices, AC clear, dependencies unblocked).

---

## 5. Sprint Exit Disposition

| Disposition | Criteria |
|---|---|
| **CLOSED — CLEAN** | All committed priority items meet DoD; zero open `S1`/`S2` regressions; staging green; retro actions assigned |
| **CLOSED — WITH CARRYOVER** | Core DoD intact for accepted items; carryover explicitly re-planned and root-caused; zero broken `main`/staging builds |
| **BLOCKED** | Broken default branch, unresolved `S1`/`S2` regression, failing security/tenant test, or unmerged waiver breach |

## 6. Sprint Exit Record

| Field | Value |
|---|---|
| Sprint ID / Dates | — |
| Committed vs Completed Points | — / — (`%`) |
| Open `S1` / `S2` / `S3` Introduced | `0 / 0 / —` |
| Debt Allocation Executed (`%`) | `—%` |
| Staging Commit SHA & Smoke Status | — |
| Retro Action Owners & Due Dates | — |
| Sign-Off (EM / Tech Lead / QA / PO) | — |
