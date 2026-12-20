# Roo Code — Debug Mode Instructions

Ground in `.ai/workflows/bug-fix.md` and `.ai/prompts/debugging-root-cause.md`.

- Reproduce the failure deterministically before editing production code.
- Trace root cause across layers (input validation, auth/tenant context, state transitions, SQL plan/locks, race conditions, async retries, caching) — never mask symptoms with try/catch swallows or arbitrary retries.
- Write a minimal regression test that fails before the fix and passes after.
- Audit adjacent code paths for the same defect class and report exact root cause, fix, blast radius, and verification output.
