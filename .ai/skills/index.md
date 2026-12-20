# External Skills Index

> **Architecture:** `developer-os` does **not** copy or vendor external skill repositories. It references external clones through [registry.json](./registry.json), resolves them via [loader.md](./loader.md) / [load-skill.mjs](./load-skill.mjs), and enforces local precedence via adapters.

---

## Quick Lookup

| Skill ID | Source | Domain / Trigger | Adapter | Local Fallback (If Clone Absent) |
|---|---|---|---|---|
| `doc-artifacts` | `anthropic` | ERP/billing PDF exports & reports | [anthropic-adapter.md](./adapters/anthropic-adapter.md) | [../domains/billing.md](../domains/billing.md) |
| `xlsx-export` | `anthropic` | CRM/ERP/billing spreadsheet exports (formula-safe) | [anthropic-adapter.md](./adapters/anthropic-adapter.md) | [../domains/erp.md](../domains/erp.md) |
| `mcp-builder` | `anthropic` | Custom MCP server authoring | [anthropic-adapter.md](./adapters/anthropic-adapter.md) | [../../mcp/custom-server-template.md](../../mcp/custom-server-template.md) |
| `frontend-design` | `anthropic` | High-craft React / Next.js UI & marketing pages | [anthropic-adapter.md](./adapters/anthropic-adapter.md) | [../ui-ux/README.md](../ui-ux/README.md) |
| `webapp-testing` | `anthropic` | Playwright E2E verification & QA flows | [anthropic-adapter.md](./adapters/anthropic-adapter.md) | [../testing/e2e-playwright.md](../testing/e2e-playwright.md) |
| `motion-polish` | `emilkowalski` | Physics-based GPU motion & micro-interactions | [emilkowalski-adapter.md](./adapters/emilkowalski-adapter.md) | [../ui-ux/motion-microinteractions.md](../ui-ux/motion-microinteractions.md) |
| `workflow-orchestrator` | `caldoai` | Architecture decomposition & review gates | [caldoai-adapter.md](./adapters/caldoai-adapter.md) | [../workflows/new-feature.md](../workflows/new-feature.md) |
| `ui-ux-system` | `ui-ux-pro-max` | Design tokens, dashboards, SaaS/landing UX | [ui-ux-pro-max-adapter.md](./adapters/ui-ux-pro-max-adapter.md) | [../ui-ux/design-tokens.md](../ui-ux/design-tokens.md) |

---

## Resolution CLI

```bash
# List all registered sources and skills
node ./.ai/skills/load-skill.mjs --list

# Resolve a skill (uses env var path from registry.json, falls back cleanly if missing)
node ./.ai/skills/load-skill.mjs frontend-design

# Filter by tag
node ./.ai/skills/load-skill.mjs --tag billing
```

## Environment Variables

Set these in your OS profile or `.env.local` (never commit machine-specific paths):

```text
ANTHROPIC_SKILLS_PATH=<local-clone-path>/skills
EMILKOWALSKI_SKILLS_PATH=<local-clone-path>/emilkowalski-skills
CALDOAI_SKILLS_PATH=<local-clone-path>/caldoai-skills
UI_UX_PRO_MAX_SKILLS_PATH=<local-clone-path>/ui-ux-pro-max
```
