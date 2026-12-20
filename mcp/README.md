# Model Context Protocol (MCP) Architecture

> **Standard:** Enterprise least-privilege, zero-trust MCP baseline for Developer OS.  
> **Precedence:** All MCP usage is governed by [AGENTS.md](../AGENTS.md) and [security-policy.md](./security-policy.md). Security always overrides convenience.

This directory provides hardened, copy-paste-ready MCP server configurations, a trust-tier server catalog, an enterprise security policy, and a blueprint for building custom internal MCP servers.

---

## Directory Layout

| File | Purpose | Default Posture |
|---|---|---|
| [mcp.json](./mcp.json) | Unified multi-server MCP profile (disabled by default until scoped) | Opt-in per project |
| [security-policy.md](./security-policy.md) | Mandatory zero-trust, least-privilege, and prompt-injection policy | Enforced |
| [server-catalog.md](./server-catalog.md) | Approved server inventory, trust tiers, permissions, and tool allow-lists | Reference |
| [github.mcp.json](./github.mcp.json) | Scoped GitHub API server (issues, PRs, code read; no destructive admin) | Read + gated PR/issue |
| [postgres.mcp.json](./postgres.mcp.json) | PostgreSQL server bound to a `SELECT`-only, RLS-enforced role | Read-only |
| [mysql.mcp.json](./mysql.mcp.json) | MySQL 8.x server bound to a `SELECT`-only account | Read-only |
| [mongodb.mcp.json](./mongodb.mcp.json) | MongoDB 7+ server in explicit read-only mode | Read-only |
| [filesystem.mcp.json](./filesystem.mcp.json) | Filesystem server strictly jailed to workspace subdirectories | Scoped workspace |
| [playwright.mcp.json](./playwright.mcp.json) | Browser automation server in isolated headless sandbox | Isolated browser |
| [context7.mcp.json](./context7.mcp.json) | Up-to-date framework & library documentation lookup | Read-only external |
| [custom-server-template.md](./custom-server-template.md) | Blueprint for hardened TypeScript/Node.js internal MCP servers | Engineering guide |

For VS Code native MCP integration (with interactive secret prompts via `${input:...}`), see [.vscode/mcp.json](../.vscode/mcp.json).

---

## Client Compatibility Matrix

Different AI coding clients expect slightly different top-level JSON wrapper keys:

| Client | Config File Location | Top-Level Key | Secret Reference Syntax |
|---|---|---|---|
| **VS Code (Copilot / Agent)** | `.vscode/mcp.json` | `"servers"` (+ `"inputs"`) | `${input:id}` / `${env:VAR}` |
| **Claude Code** | `.mcp.json` (project root) | `"mcpServers"` | `${VAR}` |
| **Claude Desktop** | OS config path | `"mcpServers"` | OS env / launcher script |
| **Cursor** | `.cursor/mcp.json` | `"mcpServers"` | `${env:VAR}` |
| **Antigravity / Gemini CLI** | Client settings JSON | `"mcpServers"` | `${env:VAR}` |

All `mcp/*.mcp.json` files use the portable `"mcpServers"` schema with `"command"`, `"args"`, and `"env"` fields and zero embedded secrets.

---

## Quick Start (Zero-Trust Onboarding)

1. **Read the policy first:** Review [security-policy.md](./security-policy.md) and confirm the target server's trust tier in [server-catalog.md](./server-catalog.md).
2. **Pin package versions:** Before enabling any server in a real project, replace `<PINNED_VERSION>` or floating `@latest` tags with a verified semver version and commit the lockfile or container digest.
3. **Provision least-privilege credentials:**
   - **Databases:** Create a dedicated read-only role (`mcp_readonly`) with `statement_timeout`, `max_execution_time`, or equivalent limits, and never point MCP at production primary writers.
   - **GitHub:** Issue a fine-grained PAT scoped only to target repositories with minimal permissions (see [server-catalog.md](./server-catalog.md)).
   - **Filesystem:** Replace `<WORKSPACE_ROOT>` with the exact project directory path — never `/` or `$HOME`.
4. **Copy only what you need:** Enable only the servers required for the active task; disable unused servers to reduce prompt-injection surface and token overhead.
5. **Verify tool allow-lists:** In your client UI, set mutating/external tools to **Ask every time** (human-in-the-loop approval). Never enable global auto-approve for write, exec, network, or DB mutation tools.

---

## Architecture Overview

```text
+------------------------------------------------------------------+
|                        AI Coding Client                          |
|         (VS Code / Claude Code / Gemini / Antigravity)           |
|  - Treats ALL MCP tool output as untrusted data                  |
|  - Enforces human approval gate on mutating/destructive tools    |
|  - Applies tool allow-lists & disables unused servers            |
+-------------------------------+----------------------------------+
                                | stdio / Streamable HTTP + TLS
                                v
+------------------------------------------------------------------+
|              Isolated MCP Server Process (Pinned)                |
|  - Non-root user, read-only container rootfs where supported     |
|  - Zod/schema input validation & strict argument allow-lists     |
|  - Structured audit logging (secrets/PII redacted)               |
|  - No ambient credential inheritance                             |
+-------------------------------+----------------------------------+
                                | Scoped Role / Fine-Grained Token
                                v
+------------------------------------------------------------------+
|        Target Resource (Read-Only Replica / Staging / Repo)      |
|  - Postgres/MySQL/Mongo: mcp_readonly (SELECT/find only, RLS)    |
|  - Filesystem: jailed workspace root, no .env / .ssh / .git      |
|  - GitHub: fine-grained repo-scoped PAT, no org admin            |
|  - Playwright: ephemeral browser profile, blocked internal IPs   |
+------------------------------------------------------------------+
```

---

## Validation

Run the repository integrity check after editing any JSON configuration:

```bash
node ./scripts/validate-repo.mjs
```

```powershell
pwsh -File ./scripts/validate-repo.ps1
```

All `.json` files in this directory must remain strictly valid JSON (no comments, no trailing commas) and pass `.gitleaks.toml` secret scanning.
