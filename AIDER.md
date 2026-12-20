# AIDER.md — Aider Adapter

> **Single Source of Truth:** [AGENTS.md](./AGENTS.md). Do not duplicate universal engineering rules here.  
> **Config Template:** [ai-ecosystem/configs/aider.conf.yml.template](./ai-ecosystem/configs/aider.conf.yml.template).

## Tool-Specific Behavior

- **Read-Only Conventions:** Load `AGENTS.md`, `.ai/memory/forbidden-patterns.md`, and the single matching `.ai/contexts/<stack>.md` as `read:` files — keep editable `/add` set strictly minimal to files being changed.
- **Architect / Editor Split:** Use Architect mode for multi-file designs, migrations, auth/billing logic, and refactors before applying edits.
- **Commit Hygiene:** Disable auto-commits when running unreviewed changes or enforce `commitlint.config.js` / `automation/scripts/check-commit.mjs` on every commit message.
- **Repo Map Budget:** Exclude generated artifacts, lockfiles, `node_modules/`, `vendor/`, and binary 3D/media assets via `.aiderignore`.
- **Verification:** Configure explicit `--test-cmd` / `--lint-cmd` or run checks manually; never accept unverified edits.
