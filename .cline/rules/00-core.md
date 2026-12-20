# Cline Core Rules

Canonical contract: [AGENTS.md](../../AGENTS.md).

- Read existing files, configs, and tests before modifying code.
- Plan multi-file changes explicitly (scope, boundaries, failure modes, security, verification).
- Keep edits minimal and surgical; avoid speculative refactors.
- Verify every import, env var, DB column, and CLI flag against the workspace.
- Run tests/checks and report exact outcomes and unverified gaps.
