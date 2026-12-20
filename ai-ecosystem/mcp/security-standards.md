# MCP Operational Security Standards

> **Purpose:** Day-2 operational hardening, secret lifecycle, transport controls, drift detection, and incident response for MCP deployments.  
> **Non-Duplication:** Core zero-trust principles, trust tiers, Lethal Trifecta rules, and DB SQL grant templates are defined in [../../mcp/security-policy.md](../../mcp/security-policy.md). This guide adds **operational execution controls**.

---

## 1. Runtime Isolation Controls

| Control | Requirement | Verification Method |
|---|---|---|
| **Process Least Privilege** | Run MCP subprocesses under the developer's unprivileged account or dedicated container UID (`> 1000`, never `root`). | `docker inspect` / process owner check |
| **Immutable Root Filesystem** | Mount container rootfs read-only (`--read-only`); grant `/tmp` via size-capped `tmpfs` only when required. | Container runtime config review |
| **Kernel Capabilities** | Drop all Linux capabilities (`--cap-drop=ALL`) and set `--security-opt=no-new-privileges`. | Container policy / compose diff |
| **Resource Ceilings** | Cap CPU, memory, query runtime (`5s`), tool timeout (`30s`), and payload size to prevent DoS or token exhaustion. | Server manifest + smoke test |
| **Ambient Env Scrubbing** | Pass an explicit allow-list of env vars (`env_vars` / minimal `env` block); never pass full shell environment. | Review client config template |

---

## 2. Transport Hardening Checklist

### Local `stdio`
- Verify the binary/package path resolves to a pinned version inside a trusted directory or container digest.
- Enforce JSON-RPC-only traffic on `stdout`; redirect diagnostics and audit events strictly to `stderr`.
- Reject command strings built dynamically from user prompts or external tool output.

### Remote Streamable HTTP
- Terminate TLS 1.3 with valid certificates (no `NODE_TLS_REJECT_UNAUTHORIZED=0` or `--insecure`).
- Authenticate every request using short-lived OAuth 2.1 tokens, fine-grained bearer tokens, or mTLS.
- Validate HTTP `Origin` and `Host` headers server-side to prevent DNS rebinding and CSRF-style local exploitation.
- Bind dev sidecars strictly to `127.0.0.1` — never `0.0.0.0` without authenticated reverse-proxy policy.

---

## 3. Secret Lifecycle & Rotation Runbook

1. **Provisioning:** Issue task-specific credentials (fine-grained PATs, `mcp_readonly` DB roles, scoped Figma tokens) stored in an OS keychain, password manager, or secret manager.
2. **Injection:** Reference via `${env:VAR}`, `${input:id}`, or `${{ secrets.VAR }}` depending on the client (see [./client-onboarding-guide.md](./client-onboarding-guide.md)).
3. **Pre-Commit Screening:** Run `.gitleaks.toml` / `node ./scripts/validate-repo.mjs` before pushing any MCP config change.
4. **Rotation Cadence:**
   - GitHub fine-grained PATs & API keys: ≤ 90 days (or immediately on role/project change).
   - Staging DB credentials: per sprint, or short-lived IAM/OIDC tokens where available.
   - Offboarding: revoke all personal MCP-issued tokens immediately on team exit.

---

## 4. Telemetry Redaction & Drift Detection

- **Mandatory Redaction Patterns:** Before emitting logs or error traces, scrub `Authorization`, `Cookie`, `Set-Cookie`, URI passwords (`scheme://user:pass@host`), API key prefixes, and PII fields.
- **Tool-Schema Drift Check:** Re-audit a server whenever its pinned version changes. Unexpected new tools, broadened parameter schemas, or altered descriptions (potential rug-pull/prompt-injection vectors) **must** block rollout until reviewed.
- **Config Drift Check:** CI validates that shared templates in `ai-ecosystem/mcp/servers/` and `ai-ecosystem/mcp/registry.json` keep `defaultEnabled: false` and pass [./registry.schema.json](./registry.schema.json).

---

## 5. Incident Containment & Response

If a secret leaks into a prompt/log, a tool behaves unexpectedly, or an indirect prompt injection attempts a side effect:

1. **Disable immediately:** Disconnect/disable the offending server across active client sessions.
2. **Revoke & rotate:** Invalidate exposed tokens, PATs, or DB credentials immediately — do not wait for scheduled rotation.
3. **Preserve redacted evidence:** Retain correlation IDs, timestamps, `serverId`, `toolName`, and decision records (scrubbing raw secrets before sharing).
4. **Audit blast radius:** Review repo commits, GitHub API audit logs, DB query logs, and outbound network logs for the affected window.
5. **Document & remediate:** Record root cause, tightened allow-lists/guards, and regression checks in an ADR under `architecture/adr/`.
