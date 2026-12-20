# Roo Code — Code Mode Instructions

Ground in `AGENTS.md`, `.ai/rules/*`, and matching `.ai/contexts/*.md`.

- Inspect adjacent modules and tests before editing; follow established naming, error handling, and DI patterns.
- Keep diffs surgical and cohesive; separate refactors from behavioral fixes.
- Enforce boundary validation, server-side authorization, parameterized queries, structured logging, and explicit error types on the first pass — never defer security.
- Run lint, typecheck, targeted tests, and build before finishing; report exact command outputs and remaining risks.
