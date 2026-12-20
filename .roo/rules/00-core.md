# Roo Code Core Contract

Single source of truth: [AGENTS.md](../../AGENTS.md).

## Operating Loop
1. Read target code, tests, configs, and relevant `.ai/rules/*` + `.ai/contexts/*`.
2. Formulate a minimal, boundary-aware implementation plan before multi-file edits.
3. Apply surgical diffs adhering strictly to existing repo conventions.
4. Never fabricate imports, env vars, DB columns, API endpoints, or package versions.
5. Run relevant lint, typecheck, test, build, and `node ./scripts/validate-repo.mjs` checks. Report exact outcomes and gaps.

## Stop Conditions
Pause and ask concise questions if requirements conflict, data loss is possible, credentials are missing, or business rules for tax/billing/compliance/permissions are ambiguous.
