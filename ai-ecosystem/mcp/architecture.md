# MCP Architecture & Isolation Boundaries

> **Goal:** Define the runtime topology, transport contracts, trust boundaries, and audit flow for MCP integrations across Developer OS.  
> **Policy Reference:** Mandatory security rules are governed by [../../mcp/security-policy.md](../../mcp/security-policy.md).

---

## 1. Host, Client, and Server Roles

| Layer | Responsibility | Trust Posture |
|---|---|---|
| **MCP Host** | AI IDE, CLI, or desktop app (`gemini`, `claude-code`, `copilot`, `cursor`, `windsurf`, `roo-code`, `cline`, `codex-cli`, `continue`). Manages user consent, lifecycle, env injection, and context assembly. | Trusted orchestrator; enforces HITL approval gates |
| **MCP Client** | Protocol adapter inside the Host maintaining a 1:1 connection with one server, negotiating capabilities, validating JSON-RPC framing, and enforcing tool allow-lists. | Mediates untrusted tool responses before LLM injection |
| **MCP Server** | Isolated subprocess or remote service exposing `tools`, `resources`, and `prompts` backed by scoped credentials. | Partially trusted boundary; **zero ambient credentials** |
| **Target Resource** | Local workspace slice, read-only DB replica, fine-grained GitHub API, ephemeral browser, or docs service. | Enforces hard authorization (`SELECT`-only, workspace jail, PAT scope) |

---

## 2. Topology & Audit Flow

```mermaid
flowchart LR
    U["Developer (HITL Approval)"] --> H["MCP Host (AI Client UI / CLI)"]
    H --> C["MCP Client Adapter (1:1 per Server)"]
    C -->|"stdio (JSON-RPC) or Streamable HTTP (TLS + Auth)"| S["Isolated MCP Server Process / Container"]
    S -->|"Scoped Role / Fine-Grained Token"| R["Target Resource (Repo / DB Replica / API)"]
    S -.->|"Structured Audit Logs (stderr / OTel, redacted)"| A["Audit Log Sink (JSONL / SIEM)"]
    R -->|"Untrusted Data Payload"| S
    S -->|"Schema-Checked Response"| C
    C -->|"Marked Untrusted Context"| H
```

---

## 3. Transport Selection: `stdio` vs Streamable HTTP

| Dimension | `stdio` (Local Subprocess) | Streamable HTTP (Remote / Sidecar) |
|---|---|---|
| **Best For** | Local workspace tools (`filesystem`, `git`), single-developer DB tunnels, ephemeral `playwright` | Shared team/staging read-only servers, centrally audited internal APIs, CI sidecars |
| **Framing** | Newline-delimited JSON-RPC 2.0 over `stdin`/`stdout`; diagnostics strictly on `stderr` | HTTP POST/GET with optional SSE streaming over HTTPS/TLS 1.3 |
| **Auth Model** | OS process ownership + explicit scrubbed `env` allow-list | OAuth 2.1 / short-lived bearer tokens / mTLS; strict `Origin` header validation |
| **Network Exposure** | None (no open listening port) | Bind to loopback (`127.0.0.1`) or private VPC/ingress only; never unauthenticated `0.0.0.0` |
| **Failure Mode** | Accidental `stdout` logging corrupts JSON-RPC framing (EOF/parse crash) | TLS misconfig, DNS rebinding, expired tokens (`401`/`403`), proxy idle timeouts |
| **Default Recommendation** | **Default for local dev** | **Default for shared team/staging services** |

---

## 4. Isolation Boundaries (Defense in Depth)

1. **Process & Environment Boundary:** Launch `stdio` servers with a minimal `env` map. Do not inherit `AWS_*`, SSH agents, browser cookies, or unrelated `.env` secrets.
2. **Container Boundary (Recommended for Tier 2 & DB/Docker Servers):** Run as non-root UID with `--read-only`, `--cap-drop=ALL`, `--security-opt=no-new-privileges`, memory/CPU limits, and explicit bind mounts.
3. **Filesystem Boundary:** Mount only the active repository root (or tighter subdirectories). Exclude `.env*`, `.git/config`, `*.pem`, `*.key`, and OS home directories (`~/.ssh`, `~/.aws`).
4. **Network Boundary:** Block private cloud metadata (`169.254.169.254`) and RFC1918 ranges from browser/fetch servers unless explicitly scoped to a local test server (`127.0.0.1`).
5. **Resource Authorization Boundary:** Enforce read-only permissions directly in PostgreSQL/MySQL roles, GitHub fine-grained PATs, and API scopes — never solely in prompts or client config toggles.

---

## 5. Logging & Audit Pipeline

- **`stdout` is protocol-only** for `stdio` servers. Route all operational logs to `stderr` or an out-of-band telemetry sink.
- **Structured JSON event fields:** `timestamp`, `requestId`, `clientId`, `serverId`, `toolName`, `durationMs`, `decision` (`allow` | `deny` | `hitl-approved`), and `status` (`ok` | `error` | `timeout`).
- **Redaction before emit:** Strip authorization headers, cookies, connection string passwords, API keys, PII columns, and full tool payloads prior to serialization.
- **Retention & correlation:** Propagate correlation IDs from host task/PR sessions to server logs so anomalous tool chains can be traced without exposing secrets.

---

## 6. Related Documents

- [./security-standards.md](./security-standards.md) — runtime hardening and secret lifecycle
- [./permission-model.md](./permission-model.md) — 4-tier tool classification matrix
- [./troubleshooting-guide.md](./troubleshooting-guide.md) — `stdio` EOF, pathing, and transport debugging
