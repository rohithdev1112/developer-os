# ROO.md — Roo Code Adapter

> **Single Source of Truth:** [AGENTS.md](./AGENTS.md). Do not duplicate universal rules here.  
> **Rule Surface:** [.roorules](./.roorules), `.roo/rules/*.md`, and `.roo/rules-<mode>/instructions.md`.

## Tool-Specific Behavior

- **Mode Routing:**
  - `architect` → C4 boundaries, OpenAPI/DB/RLS contracts, ADRs (`.roo/rules-architect/instructions.md`).
  - `code` → minimal, secure-by-default implementation (`.roo/rules-code/instructions.md`).
  - `debug` → reproduction-first root-cause fixes + regression tests (`.roo/rules-debug/instructions.md`).
- **Context Files:** Reference `@AGENTS.md`, matching `@.ai/contexts/<stack>.md`, and target source/test files explicitly.
- **External Skills:** Use [.ai/skills/registry.json](./.ai/skills/registry.json) and `node ./.ai/skills/load-skill.mjs <id>` to inspect external skill paths without copying external skill trees into the repo.
- **Approval Gates:** Require explicit human approval for schema drops, production writes, force-pushes, secret access, or installing new dependencies.
- **Verification:** Execute exact lint/typecheck/test/validation commands in the terminal and report raw outcomes.
