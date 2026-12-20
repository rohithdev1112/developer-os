# AI-Assisted Execution Workflow Template

> Deterministic loop for executing multi-file tasks with AI coding agents without drift or vibe coding.

## Phase 1 — Grounding (Read-Only)
- [ ] Read `AGENTS.md` and the single active tool adapter (`CLAUDE.md` / `GEMINI.md` / `CURSOR.md` / etc.).
- [ ] Read target module files, adjacent tests, and matching `.ai/contexts/<stack>.md`.
- [ ] Resolve external skills via `node ./.ai/skills/load-skill.mjs <id>` if needed (use fallback doc if absent).

## Phase 2 — Contract & Risk Plan
- [ ] List exact files to create/modify (zero speculative edits).
- [ ] Define boundary schemas, authz/tenant checks, DB/migration impact, and failure modes.
- [ ] Define exact verification commands before writing code.

## Phase 3 — Surgical Implementation
- [ ] Implement in dependency order: `schema/migration -> domain/ports -> service -> transport -> UI/client`.
- [ ] Enforce security, strict typing, error handling, and logging on the first pass.

## Phase 4 — Empirical Verification
- [ ] Run lint, typecheck, unit/integration tests, and build.
- [ ] Inspect `git diff` for leaked secrets, debug logs, `any`, dead code, or unintended churn.

## Phase 5 — Handoff Report
- [ ] Report changed files, exact verification output, unverified paths, and follow-up risks.
