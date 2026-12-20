# MCP Best Practices & Governance Standards

> **Goal:** Keep MCP usage fast, reliable, token-efficient, and hardened across all Developer OS projects and AI clients.  
> **Policy Reference:** Mandatory security requirements live in [../../mcp/security-policy.md](../../mcp/security-policy.md) and [./security-standards.md](./security-standards.md).

---

## 1. Tool-Count Budget & Progressive Enablement

Every enabled MCP tool injects its full JSON schema into the model's context window on every turn — wasting tokens and increasing wrong-tool selection and prompt-injection surface.

| Budget Guideline | Target | Action When Exceeded |
|---|---|---|
| **Active concurrent servers** | **≤ 3–4 per session** | Disable servers unused for the current task |
| **Total active tool schemas** | **≤ 25–40 tools** | Switch to narrower capability flags (e.g., `--caps=core`) or disable overlapping servers |
| **Tools per single server** | **≤ 12 recommended** | Split oversized custom servers by domain or expose coarse, cohesive tools |
| **Output payload size** | **Bounded & paginated** | Enforce `LIMIT`, cursor pagination, field projection, and truncation warnings |

---

## 2. Deny-by-Default Configuration Hygiene

- Ship every shared template with `defaultEnabled: false` (or `mcpServers: []` / empty allow-lists).
- Keep personal/experimental server toggles in untracked local config, never committed enabled in shared repos.
- Pair every mutating tool with an explicit human approval gate — never enable global auto-approve for external writes, DB access, container actions, or arbitrary command execution.
- Separate sessions: do not keep untrusted external browsing tools active alongside privileged local mutation tools (Lethal Trifecta prevention).

---

## 3. Exact Pinning & Reproducibility

- Pin exact semver versions (`<pkg>@x.y.z`) or SHA-256 container digests (`image@sha256:...`) before team/CI adoption.
- Track upstream deprecation notices (for example, verify active maintenance status for `@modelcontextprotocol/server-github` vs vendor Go/Docker `github/github-mcp-server`, and `@modelcontextprotocol/server-postgres` before production adoption).
- Lock dependencies via lockfiles so CI and developer machines execute identical server code.

---

## 4. `stderr` Redaction & Clean Diagnostics

- Keep `stdout` strictly for JSON-RPC frames on `stdio` servers.
- Emit structured JSON logs on `stderr` with `requestId`, `serverId`, `toolName`, `durationMs`, `decision`, and `status`.
- Redact secrets, tokens, auth headers, URI passwords, cookies, and PII **before** writing any log line or error message.
- Return RFC-style concise error messages to the model without leaking stack traces, internal hostnames, or raw SQL internals.

---

## 5. Least Privilege at the Resource Layer

- Enforce authorization in the database role (`mcp_readonly`), fine-grained PAT scope, OS filesystem ACL, and network firewall — never rely solely on system prompt instructions.
- Prefer read-only replicas, anonymized staging data, and masked views for all DB-backed MCP connections.
- Scope `filesystem` strictly to active project subdirectories, excluding `.env*`, `.git/config`, keys, and home directories.

---

## 6. Periodic Governance Audit (Quarterly Cadence)

Every **90 days** (or after any major upgrade or security advisory):

1. **Prune stale servers:** Remove entries in project configs and [./registry.json](./registry.json) that have no active owner or usage.
2. **Rotate credentials:** Re-issue expiring fine-grained PATs, API keys, and staging DB passwords.
3. **Verify pins & advisories:** Scan pinned packages/images for CVEs, lifecycle script changes, and tool-schema drift.
4. **Re-check permissions:** Confirm no server silently expanded from `read-only` to write scopes and no client enabled global auto-approve.
5. **Re-run validation:** Execute `node ./scripts/validate-repo.mjs` and `.gitleaks.toml` scans across the repository.
