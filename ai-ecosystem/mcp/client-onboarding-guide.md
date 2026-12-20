# MCP Client Onboarding Guide (All 10 AI Agents)

> **Purpose:** Safe, consistent MCP setup checklist for every AI coding agent cataloged in [../configs/agents-registry.json](../configs/agents-registry.json).  
> **Policy Reference:** Client wrapper syntax baseline is maintained in [../../mcp/README.md](../../mcp/README.md); security rules live in [../../mcp/security-policy.md](../../mcp/security-policy.md).

---

## Universal Onboarding Checklist (Applies to Every Client)

1. Start from **zero enabled servers** (`defaultEnabled: false` / empty allow-list).
2. Enable **only** the minimal server set needed for the active task (recommended ≤ 3–4 concurrent servers).
3. Inject secrets via OS environment variables or interactive prompts — never paste tokens into repo config files.
4. Set all `scoped-write` and `hitl-approval` tools to **Ask every time**; disable global auto-approve for external writes, DB access, or shell tools.
5. Verify the client treats MCP tool output as untrusted data and keep `AGENTS.md` active as the root rule contract.
6. Disable or unload servers when the task finishes (especially `browser`, `playwright`, and `github`).

---

## Per-Agent Onboarding Matrix (10 Agents)

| Agent ID | Adapter & Config Location | Top-Level Key / Format | Secret Reference | MCP Posture & Client-Specific Steps |
|---|---|---|---|---|
| **`gemini`** | `GEMINI.md` · client settings JSON | `"mcpServers"` (JSON) | `${env:VAR}` | Enable per task only; verify tool permission prompts are active before connecting `github` or DB servers; keep `defaultEnabled` templates disabled when copying. |
| **`claude-code`** | `CLAUDE.md` · `.mcp.json` (project root) | `"mcpServers"` (JSON) | `${VAR}` | Approve project-scoped `.mcp.json` explicitly; review per-tool permissions in `/mcp` and keep mutating/external tools on prompt-every-call. |
| **`copilot`** | `COPILOT.md` · `.vscode/mcp.json` | `"servers"` + `"inputs"` (JSON) | `${input:id}` / `${env:VAR}` | Prefer interactive `${input:id}` secret prompts so tokens never sit in plaintext; restrict workspace trust before enabling local servers. |
| **`cursor`** | `CURSOR.md` · `.cursor/mcp.json` | `"mcpServers"` (JSON) | `${env:VAR}` | Leave auto-run/YOLO mode **disabled** for MCP write/exec tools; restrict servers to the active workspace and disable unused tools inside Cursor MCP settings. |
| **`windsurf`** | `WINDSURF.md` · Windsurf MCP config JSON | `"mcpServers"` (JSON) | `${env:VAR}` | Keep Cascade tool execution gated on human confirmation for external mutations; monitor active tool count to avoid context bloat. |
| **`roo-code`** | `ROO.md` · `.roo/` + MCP settings JSON | `"mcpServers"` (JSON) | `${env:VAR}` | Bind MCP tools strictly to the matching mode (`Architect` = read-only/docs, `Code` = scoped workspace, `Debug` = read-only logs/DB); never enable global auto-approve. |
| **`cline`** | `CLINE.md` · `.cline/` + MCP settings JSON | `"mcpServers"` (JSON) | `${env:VAR}` | Disable auto-approve for MCP tool calls and command execution whenever external servers (`github`, `browser`, `playwright`) are enabled. |
| **`codex-cli`** | `CODEX.md` · `~/.codex/config.toml` | `[mcp_servers.<id>]` (TOML) | `env_vars = ["VAR"]` | Start from [../configs/codex.config.toml.template](../configs/codex.config.toml.template). Keep `sandbox_mode = "workspace-write"`, `approval_policy = "on-request"`, and `network_access = false`. |
| **`aider`** | `AIDER.md` · `.aider.conf.yml` | N/A (`mcpSupport: "none"`) | OS env vars only | Start from [../configs/aider.conf.yml.template](../configs/aider.conf.yml.template). Native MCP is not enabled in the baseline; route MCP-dependent tasks to fallback `codex-cli` or load read-only exports explicitly. |
| **`continue`** | `CONTINUE.md` · `.continue/config.yaml` | `mcpServers:` (YAML list) | `${{ secrets.VAR }}` | Start from [../configs/continue.config.yaml.template](../configs/continue.config.yaml.template). Keep `mcpServers: []` by default and add only vetted, pinned entries from [./registry.json](./registry.json). |

---

## Windows-Specific Client Note

When onboarding any `stdio` MCP server on Windows via Node.js/npm, invoke `npx.cmd` (or `cmd /c npx`) if the client spawns processes directly without a shell wrapper. See [./troubleshooting-guide.md](./troubleshooting-guide.md#2-windows-npxcmd-pathing--quoting-failures).

---

## Post-Onboarding Verification

1. Confirm the client lists only the intended tools (compare against [./permission-model.md](./permission-model.md)).
2. Trigger one harmless `read-only` call and confirm logs appear on `stderr` with secrets redacted.
3. Verify a `hitl-approval` or out-of-scope action is **blocked or prompts for explicit approval**.
4. Run `git status` and `node ./scripts/validate-repo.mjs` to ensure no tokens or machine-local paths were committed.
