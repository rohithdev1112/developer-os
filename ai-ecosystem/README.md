# AI Agent Ecosystem & MCP Integration — Module 7 Index

> **Base Contract:** Inherits [../AGENTS.md](../AGENTS.md) and [../.ai/standards/base-contract.md](../.ai/standards/base-contract.md).  
> **Goal:** Keep `developer-os` **100% AI-vendor and tool-independent** across Gemini, Claude Code, GitHub Copilot Agent, Cursor, Windsurf, Roo Code, Cline, OpenAI Codex CLI, Aider, and Continue.dev.  
> **Non-Duplication Rule:** Existing root adapters (`AGENTS.md`, `GEMINI.md`, `CLAUDE.md`, `COPILOT.md`, `CURSOR.md`, `WINDSURF.md`, `ROO.md`, `CLINE.md`), [../.ai/skills/registry.json](../.ai/skills/registry.json), and [../mcp/README.md](../mcp/README.md) remain untouched and are cross-referenced here.

---

## Supported AI Agents (10)

- **Existing Root Adapters:** [GEMINI.md](../GEMINI.md) · [CLAUDE.md](../CLAUDE.md) · [COPILOT.md](../COPILOT.md) · [CURSOR.md](../CURSOR.md) · [WINDSURF.md](../WINDSURF.md) · [ROO.md](../ROO.md) · [CLINE.md](../CLINE.md)
- **Added in Module 7:** [CODEX.md](../CODEX.md) · [AIDER.md](../AIDER.md) · [CONTINUE.md](../CONTINUE.md)
- **Machine-Readable Registry:** [./configs/agents-registry.json](./configs/agents-registry.json)

---

## Module 7 Structure

| Area | Contents |
|---|---|
| `./agents/` | 16 vendor-agnostic specifications: provider abstraction, capability matrix, selection guide, routing, context loading & compression, long-term memory, session handoff, prompt chaining, multi-agent collaboration, task decomposition, and AI workflows (review, architecture, debugging, refactoring, documentation) |
| `./configs/` | Machine-readable `agents-registry.json` + portable templates for Codex CLI, Aider, and Continue.dev |
| `./mcp/` | MCP architecture, machine-readable `registry.json` + `registry.schema.json`, `manifest-template.json`, server/client onboarding guides, security standards, permission model, troubleshooting guide, best practices |
| `./mcp/servers/` | 12 deny-by-default JSON templates: `filesystem`, `git`, `github`, `postgresql`, `mysql`, `docker`, `playwright`, `browser`, `figma`, `context7`, `memory`, `sequential-thinking` |

---

## Cross-References to Previous Modules
- **AI Core & External Skills:** [../.ai/README.md](../.ai/README.md) · [../.ai/skills/README.md](../.ai/skills/README.md)
- **Core MCP Baseline:** [../mcp/README.md](../mcp/README.md) · [../mcp/security-policy.md](../mcp/security-policy.md) · [../mcp/server-catalog.md](../mcp/server-catalog.md)
- **Engineering Standards:** [../.ai/standards/README.md](../.ai/standards/README.md)
- **Automation & Verification:** [../automation/README.md](../automation/README.md) · [../scripts/validate-repo.mjs](../scripts/validate-repo.mjs)
