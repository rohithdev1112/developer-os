# MCP Troubleshooting Guide

> **Scope:** Fast diagnostics and verified remediations for common MCP runtime, transport, OS pathing, auth, database, and context-window failures across Developer OS clients.

---

## 1. `stdio` EOF / JSON-RPC Parse Errors

**Symptoms:** `Connection closed`, `EOF`, `Unexpected token ... in JSON`, or client hangs immediately after launch.

**Common Causes & Fixes:**
1. **Protocol stream pollution (`stdout` noise):** A server or dependency prints banners, npm notices, or `console.log()` lines to `stdout`.
   - *Fix:* Route all logs to `stderr` (`console.error` / structured logger targeting fd 2). Pass `--silent` / `NPM_CONFIG_LOGLEVEL=silent` if `npx` emits update notices.
2. **Immediate subprocess crash:** Missing required env var or wrong Node.js version.
   - *Fix:* Run the exact command manually in a terminal with the same env vars and inspect exit code and `stderr`.
3. **Interactive prompt blocking `stdin`:** First-run installer asks `Ok to proceed? (y)` when `-y` is omitted or package is unpinned.
   - *Fix:* Pre-install the pinned package version locally or pass `-y` strictly with an exact pinned version (`<pkg>@x.y.z`).

---

## 2. Windows `npx.cmd` Pathing & Quoting Failures

**Symptoms:** `spawn npx ENOENT`, `'npx' is not recognized`, or workspace paths with spaces fail to resolve.

**Fixes:**
1. **Explicit Windows shim:** When a client spawns `stdio` servers without a shell, use `"command": "npx.cmd"` (or `"command": "cmd"`, `"args": ["/c", "npx", "-y", "..."]`).
2. **Absolute Node binary path:** If `PATH` differs between GUI IDE launch and terminal, resolve Node directly (`where.exe node`) and reference the pre-installed entrypoint script.
3. **JSON escaping & spaces:** Escape backslashes (`C:\\repo\\src`) or use forward slashes (`C:/repo/src`) inside JSON args; keep each argument as a separate array item (never concatenate a single shell string).
4. **PowerShell vs CMD:** Verify environment variables exist in the process space that launches the IDE, not only in an ephemeral terminal tab.

---

## 3. Environment Variable Interpolation Mismatches

**Symptoms:** Server receives literal `"${env:GITHUB_MCP_TOKEN}"` or empty string `""` and fails auth.

**Fix:** Match the exact interpolation syntax required by your client (see [../../mcp/README.md](../../mcp/README.md) and [./client-onboarding-guide.md](./client-onboarding-guide.md)):
- VS Code Copilot: `${input:id}` or `${env:VAR}`
- Claude Code: `${VAR}`
- Cursor / Gemini / Antigravity / Windsurf / Roo / Cline: `${env:VAR}`
- Continue.dev YAML: `${{ secrets.VAR }}`
- Codex CLI TOML: `env_vars = ["VAR"]`

Restart the host client after updating OS-level environment variables so the spawned subprocess receives updated values.

---

## 4. Auth `401 Unauthorized` / `403 Forbidden`

**Symptoms:** API MCP servers (`github`, `figma`, remote Streamable HTTP) connect but reject tool calls.

**Checks:**
1. Confirm the token has not expired (recommended ≤ 90 days) and has no trailing whitespace/newline.
2. **GitHub:** Verify fine-grained PAT targets the exact repository (`Only select repositories`) and grants the required minimum permission (`Contents: Read`, `Issues: Read`, etc.). Check SSO authorization if the org enforces SAML SSO.
3. **Figma / Streamable HTTP:** Verify `Authorization` header format, OAuth audience/scopes, and allowed `Origin` header.

---

## 5. Database SSL & Read-Only Role Errors

**Symptoms:** `pg_hba.conf rejects connection`, `SSL/TLS required`, `cannot execute INSERT in a read-only transaction`, or `statement timeout`.

**Fixes:**
1. **SSL/TLS mismatch:** Match the database's TLS policy (`?sslmode=require` or `?sslmode=verify-full` for remote/managed staging DBs). Never disable TLS verification for remote hosts.
2. **Expected read-only denial:** Errors like `cannot execute UPDATE/DELETE in a read-only transaction` prove `mcp_readonly` is working — adjust the query to read-only `SELECT` instead of widening DB privileges.
3. **Timeout hit (`5s`):** Add indexed filters, explicit column projections, and `LIMIT` clauses; never remove `statement_timeout` to mask an unbounded table scan.
4. **MySQL host mismatch:** Confirm `'mcp_readonly'@'<ALLOWED_CLIENT_HOST>'` matches the connecting container/client IP and `MAX_USER_CONNECTIONS` is not exhausted by stale IDE sessions.

---

## 6. Startup & Tool Call Timeouts

**Symptoms:** `Request timed out`, slow first call, or hung browser/container server.

**Fixes:**
1. Pre-warm/install pinned packages or pull digest-pinned Docker images ahead of time so `npx` download latency does not exceed `startup_timeout_sec`.
2. Close orphaned `stdio` subprocesses left behind after an IDE crash.
3. For `playwright`/`browser`, verify headless flags (`--headless`, `--isolated`) and local firewall rules; avoid loading large media/PDF pages synchronously.
4. Raise `tool_timeout_sec` modestly only after confirming the underlying operation is bounded and non-blocking.

---

## 7. Context Bloat & Tool-Schema Explosion

**Symptoms:** Degraded reasoning quality, premature context compaction, slow responses, or agent choosing the wrong tool.

**Fixes:**
1. Disable all servers irrelevant to the current task — stay within the tool-count budget in [./best-practices.md](./best-practices.md).
2. Enable narrow capability flags where supported (e.g., Playwright `--caps=core`, GitHub read-only tool subsets).
3. Request paginated/filtered results (`LIMIT`, explicit column lists, scoped directory trees) instead of dumping full tables or entire repositories into context.
4. Restart the conversation/session after switching from research/browsing tasks to implementation tasks to clear stale tool schemas and untrusted payloads.
