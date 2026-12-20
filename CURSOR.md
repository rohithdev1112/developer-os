# CURSOR.md — Cursor AI Adapter

> **Single Source of Truth:** [AGENTS.md](./AGENTS.md). Do not duplicate universal rules here.  
> **Rule Surface:** [.cursorrules](./.cursorrules) and `.cursor/rules/*.mdc` (auto-scoped by glob).

## Tool-Specific Behavior

- **Rule Loading:** Keep `00-core-contract.mdc` and `10-security-owasp.mdc` `alwaysApply: true`; rely on glob-scoped `.mdc` files for stack/domain rules to protect context budget.
- **Agent / Composer Mode:** Attach only the target module, its adjacent test, and matching `.ai/contexts/<stack>.md`. Request an explicit plan before multi-file edits, migrations, or auth/billing changes.
- **Diff Discipline:** Prefer targeted edits via inline/composer diffs. Review every hunk against `.ai/reviews/pr-review.md` before accepting.
- **External Skills:** Resolve external skills through [.ai/skills/registry.json](./.ai/skills/registry.json) and [.ai/skills/loader.md](./.ai/skills/loader.md) — never copy external skill repos into this workspace.
- **MCP Safety:** Follow [mcp/security-policy.md](./mcp/security-policy.md); keep destructive actions disabled behind human approval.
- **Verification:** Run relevant terminal checks (`lint`, `typecheck`, `test`, `build`, `node ./scripts/validate-repo.mjs`) before closing a task.
