# AI Ecosystem — MCP Governance & Onboarding

> **Scope:** Operational governance, vendor-neutral onboarding, client integration, permission matrices, troubleshooting, and machine-readable registries for Model Context Protocol (MCP) servers across Developer OS.  
> **Single Source of Truth:** Core security policy, SQL read-only grant scripts, and baseline standalone configs live in [../../mcp/README.md](../../mcp/README.md) and are **not duplicated here**.

---

## Core Baseline Cross-References

| Baseline Document | Responsibility |
|---|---|
| [../../mcp/README.md](../../mcp/README.md) | Core MCP baseline, client wrapper compatibility, and quick-start |
| [../../mcp/security-policy.md](../../mcp/security-policy.md) | Mandatory zero-trust policy, trust tiers, prompt-injection defense, DB read-only grants |
| [../../mcp/server-catalog.md](../../mcp/server-catalog.md) | Baseline catalog for existing servers (`github`, `postgres`, `mysql`, `mongodb`, `filesystem`, `playwright`, `context7`) |
| [../../mcp/custom-server-template.md](../../mcp/custom-server-template.md) | Hardened TypeScript/Node.js blueprint for Tier 3 internal MCP servers |
| [../configs/agents-registry.json](../configs/agents-registry.json) | Machine-readable catalog of the 10 supported AI coding agents |

---

## Directory Contents (11 Governance Files)

| File | Purpose |
|---|---|
| [./README.md](./README.md) | Index and cross-reference map (this file) |
| [./architecture.md](./architecture.md) | Host/client/server topology, `stdio` vs Streamable HTTP, isolation boundaries, and audit flow |
| [./registry.json](./registry.json) | Machine-readable catalog referencing all 12 deny-by-default templates in `./servers/` |
| [./registry.schema.json](./registry.schema.json) | JSON Schema Draft 2020-12 validator for `registry.json` |
| [./manifest-template.json](./manifest-template.json) | Reusable manifest template for proposing and auditing new MCP servers |
| [./server-onboarding-guide.md](./server-onboarding-guide.md) | Step-by-step vetting, pinning, sandboxing, secret scoping, and ADR approval workflow |
| [./client-onboarding-guide.md](./client-onboarding-guide.md) | Safe MCP onboarding checklist for all 10 AI coding agents |
| [./security-standards.md](./security-standards.md) | Operational runtime controls complementing [../../mcp/security-policy.md](../../mcp/security-policy.md) |
| [./permission-model.md](./permission-model.md) | 4-tier permission matrix (`read-only`, `scoped-write`, `hitl-approval`, `forbidden`) across 12 servers |
| [./troubleshooting-guide.md](./troubleshooting-guide.md) | Diagnostics and fixes for `stdio` EOF, Windows `npx.cmd`, env interpolation, auth, DB SSL, timeouts, context bloat |
| [./best-practices.md](./best-practices.md) | Tool-count budgets, deny-by-default hygiene, pinning, redaction, and periodic audit cadence |

---

## Deny-by-Default Server Templates (`./servers/`)

`./registry.json` maps 12 portable server templates stored under `./servers/` (all shipped with `defaultEnabled: false`):

`filesystem.json` · `git.json` · `github.json` · `postgresql.json` · `mysql.json` · `docker.json` · `playwright.json` · `browser.json` · `figma.json` · `context7.json` · `memory.json` · `sequential-thinking.json`

---

## Verification

1. Confirm JSON validity and schema compliance of `./registry.json` against `./registry.schema.json`.
2. Run `node ./scripts/validate-repo.mjs` to check JSON syntax, relative links, minimum Markdown length, and secret patterns.
3. Review every enabled server against [../../mcp/security-policy.md](../../mcp/security-policy.md) and [./permission-model.md](./permission-model.md) before activation.
