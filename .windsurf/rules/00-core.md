# Windsurf Core Rules

Canonical contract: [AGENTS.md](../../AGENTS.md).

## Execution Protocol
1. Inspect existing code, configs, tests, and matching `.ai/rules/*` before writing.
2. Plan multi-file or risky changes (boundaries, data/API contract, failure modes, security, verification) before editing.
3. Keep diffs minimal and surgical — no speculative refactors or unrelated formatting churn.
4. Never invent packages, env vars, DB columns, endpoints, or CLI flags. Verify against repo files.
5. Run relevant verification commands and report exact output plus any unverified gaps.

## Hard Quality Gates
- Zero `any`, zero unjustified `@ts-ignore`, zero empty `catch {}`, zero floating promises.
- Validate all external inputs at system boundaries.
- Never duplicate domain logic across layers.
- Never commit secrets, `.env` files, build artifacts, or unrelated lockfile changes.
