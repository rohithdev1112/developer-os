# CODEX.md — OpenAI Codex CLI Adapter

> **Single Source of Truth:** [AGENTS.md](./AGENTS.md). Do not duplicate universal engineering rules here.  
> **Config Template:** [ai-ecosystem/configs/codex.config.toml.template](./ai-ecosystem/configs/codex.config.toml.template).

## Tool-Specific Behavior

- **Instruction Discovery:** Codex CLI reads `AGENTS.md` automatically at repository root; keep project overrides terse inside local `AGENTS.md` or ADRs.
- **Sandbox & Approvals:** Default to workspace-write sandbox with explicit approval before network calls, package installs, destructive git/DB commands, or secret reads.
- **Context Discipline:** Inspect target files and matching `.ai/contexts/<stack>.md` before editing; ignore `node_modules/`, `vendor/`, `dist/`, `.next/`, and lockfiles.
- **External Skills & MCP:** Resolve external skills through [`.ai/skills/registry.json`](./.ai/skills/registry.json) (never copy external repos); follow [`mcp/security-policy.md`](./mcp/security-policy.md) and [`ai-ecosystem/mcp/permission-model.md`](./ai-ecosystem/mcp/permission-model.md).
- **Verification:** Run exact lint, typecheck, test, build, and `node ./scripts/validate-repo.mjs` commands and report raw exit statuses.
