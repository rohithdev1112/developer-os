# CONTINUE.md — Continue.dev Adapter

> **Single Source of Truth:** [AGENTS.md](./AGENTS.md). Do not duplicate universal engineering rules here.  
> **Config Template:** [ai-ecosystem/configs/continue.config.yaml.template](./ai-ecosystem/configs/continue.config.yaml.template).

## Tool-Specific Behavior

- **Rules & Context:** Mount `AGENTS.md` as the primary workspace rule and add matching `.ai/rules/*.md` via explicit file/folder context providers rather than stuffing the full `.ai/` tree.
- **Model Role Separation:** Route autocomplete to fast low-latency models, chat/architecture/security reviews to strongest reasoning models (see [ai-ecosystem/agents/agent-selection-guide.md](./ai-ecosystem/agents/agent-selection-guide.md)).
- **MCP Integration:** Register only approved servers from [ai-ecosystem/mcp/registry.json](./ai-ecosystem/mcp/registry.json) with `"disabled": true` default and read-only DB roles.
- **Diff Review & Verification:** Apply edits interactively, review against `.ai/reviews/pr-review.md`, and run lint, typecheck, tests, and `node ./scripts/validate-repo.mjs`.
