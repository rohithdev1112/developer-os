# AI Project Bootstrap Checklist Template

> Use when attaching `developer-os` AI core to a new or existing client repository.

## 1. Contract Files (Root)
- [ ] Copy/sync `AGENTS.md` and only the needed tool adapters (`CLAUDE.md`, `GEMINI.md`, `COPILOT.md`, `CURSOR.md`, `WINDSURF.md`, `ROO.md`, `CLINE.md`).
- [ ] Do **not** copy external skill repositories into the target repo; link via `.ai/skills/registry.json` and env vars.

## 2. Project Memory Initialization
- [ ] Create `.ai/memory/project-standards.md` from `.ai/memory/templates/project-memory-template.md`.
- [ ] Populate domain glossary from `.ai/memory/templates/domain-glossary-template.md`.
- [ ] Record initial stack/tenancy/auth ADRs under `architecture/adr/`.

## 3. Context Selection
- [ ] Select exactly one primary `.ai/contexts/<stack>.md` (and `enterprise-saas.md` if multi-tenant CRM/ERP/Billing).
- [ ] Configure `.cursor/rules/*.mdc` globs to match actual project paths.

## 4. Verification Wiring
- [ ] Wire `scripts/validate-repo.mjs` (or project equivalent), secret scanning (`gitleaks`), lint, typecheck, and tests into CI and Git hooks.
- [ ] Confirm `mcp/` defaults remain deny-by-default and read-only for database inspection.
