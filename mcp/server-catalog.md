# MCP Server Catalog

> **Purpose:** Approved inventory of MCP servers for Developer OS, including trust tiers, required env vars, least-privilege scopes, recommended tool allow-lists, and prohibited operations.  
> **Policy:** All servers must comply with [security-policy.md](./security-policy.md).

---

## Catalog Summary

| Server ID | Package / Source | Trust Tier | Default Access | Config File |
|---|---|---|---|---|
| `github` | `@modelcontextprotocol/server-github` | Tier 1 (Official) | Repo-scoped read; gated PR/issue writes | [github.mcp.json](./github.mcp.json) |
| `postgres-readonly` | `@modelcontextprotocol/server-postgres` | Tier 1 (Official) | Read-only (`SELECT` + `default_transaction_read_only`) | [postgres.mcp.json](./postgres.mcp.json) |
| `mysql-readonly` | `@benborla29/mcp-server-mysql` | Tier 2 (Community) | Read-only (`SELECT` + write flags `false`) | [mysql.mcp.json](./mysql.mcp.json) |
| `mongodb-readonly` | `@mongodb-js/mongodb-mcp-server` | Tier 1 (Vendor) | Read-only (`--readOnly` + `read` role) | [mongodb.mcp.json](./mongodb.mcp.json) |
| `filesystem-workspace` | `@modelcontextprotocol/server-filesystem` | Tier 1 (Official) | Scoped workspace directory only | [filesystem.mcp.json](./filesystem.mcp.json) |
| `playwright-isolated` | `@playwright/mcp` | Tier 1 (Vendor) | Isolated headless browser (`localhost`/test only) | [playwright.mcp.json](./playwright.mcp.json) |
| `context7-docs` | `@upstash/context7-mcp` | Tier 1 (Vendor) | Read-only external documentation | [context7.mcp.json](./context7.mcp.json) |

> **Version Pinning Note:** Standalone config files omit hard-coded patch numbers so they do not drift stale inside this baseline template. When copying a server config into a project repository or CI pipeline, pin the exact verified version (`<package>@x.y.z`) or digest-pinned container image and record it in the project lockfile.

> **Upstream Note (GitHub & Postgres):** Check the official vendor release stream when pinning (`github/github-mcp-server` Go/Docker server is also available as an actively maintained Tier 1 alternative to the archived npm `@modelcontextprotocol/server-github` package; similarly verify active maintenance status for `@modelcontextprotocol/server-postgres` before adopting in production teams).

---

## Detailed Server Profiles

### 1. GitHub (`github`)
- **Config:** [github.mcp.json](./github.mcp.json)
- **Required Env:** `GITHUB_MCP_TOKEN` (fine-grained PAT, expiration ≤ 90 days)
- **Minimum Token Scopes (Read-Only Analysis):**
  - Repository access: **Only select repositories** (never All repositories)
  - Permissions: `Contents: Read`, `Issues: Read`, `Pull requests: Read`, `Metadata: Read`
- **Optional Elevated Scopes (Gated HITL Only):**
  - `Issues: Read and write`, `Pull requests: Read and write`
- **Recommended Tool Allow-List:**
  - *Auto/Task-allowed:* `get_file_contents`, `list_issues`, `get_issue`, `list_pull_requests`, `get_pull_request`, `get_pull_request_files`, `search_code`, `search_issues`
  - *HITL approval required:* `create_issue`, `add_issue_comment`, `create_pull_request`, `create_pull_request_review`
- **Prohibited:** Org admin tokens, `delete_repository`, force-push, auto-merge to `main`, reading repository secrets.

---

### 2. PostgreSQL (`postgres-readonly`)
- **Config:** [postgres.mcp.json](./postgres.mcp.json)
- **Required Env:** `POSTGRES_READONLY_URL` (e.g., `postgresql://<DB_USER>:<DB_PASSWORD>@<DB_HOST>:5432/<DB_NAME>?sslmode=require`)
- **Server-Side Hardening:**
  - Dedicated `mcp_readonly` role with `default_transaction_read_only = on`
  - `statement_timeout = '5s'`, `lock_timeout = '2s'`
  - RLS enforced (no `BYPASSRLS`), PII/secret columns excluded via column grants or masked views
- **Recommended Tool Allow-List:** `query` (read-only `SELECT` / `EXPLAIN` only)
- **Prohibited:** Primary prod writer connections, `INSERT`/`UPDATE`/`DELETE`/`DROP`/`ALTER`/`COPY`, `EXPLAIN ANALYZE` on mutating CTEs.

---

### 3. MySQL 8.x (`mysql-readonly`)
- **Config:** [mysql.mcp.json](./mysql.mcp.json)
- **Required Env:** `MYSQL_READONLY_HOST`, `MYSQL_READONLY_PORT`, `MYSQL_READONLY_USER`, `MYSQL_READONLY_PASSWORD`, `MYSQL_READONLY_DB`
- **Server-Side Hardening:**
  - Dedicated `'mcp_readonly'` user with `GRANT SELECT ON <db>.*` only
  - Server config flags explicitly locked: `ALLOW_INSERT_OPERATION="false"`, `ALLOW_UPDATE_OPERATION="false"`, `ALLOW_DELETE_OPERATION="false"`
  - Query time limit (`max_execution_time = 5000`) and connection cap (`MAX_USER_CONNECTIONS 3`)
- **Review Requirement:** Tier 2 community package — audit source and pin exact version before installing in team workspaces.
- **Prohibited:** `root` user, `FILE`/`SUPER` privileges, DDL/DML operations, unencrypted connections to remote hosts.

---

### 4. MongoDB 7+ (`mongodb-readonly`)
- **Config:** [mongodb.mcp.json](./mongodb.mcp.json)
- **Required Env:** `MONGODB_READONLY_URI` (e.g., `mongodb+srv://<DB_USER>:<DB_PASSWORD>@<CLUSTER_HOST>/<DB_NAME>?retryWrites=true&w=majority`)
- **Server-Side Hardening:**
  - Dedicated user with `{ role: "read", db: "<DB_NAME>" }` only
  - Explicit `--readOnly` CLI flag enforced (defense-in-depth)
- **Recommended Tool Allow-List:** `find`, `count`, `aggregate` (without `$out`/`$merge`), `list-collections`, `list-databases`, `collection-schema`, `collection-indexes`, `explain`
- **Prohibited:** `readWrite`/`dbAdmin` roles, `$where` JS execution, `drop-collection`, `delete-many`, `insert-many`, `update-many`.

---

### 5. Filesystem (`filesystem-workspace`)
- **Config:** [filesystem.mcp.json](./filesystem.mcp.json)
- **Required Env:** `MCP_WORKSPACE_ROOT` (absolute path to the active repository directory)
- **Recommended Scoping:**
  - Narrow further to specific subdirectories (e.g., `<WORKSPACE_ROOT>/src`, `<WORKSPACE_ROOT>/docs`) when full repo access is unnecessary
  - Run as unprivileged user whose OS ACL denies access to `.env`, `~/.ssh`, `~/.aws`, and keystores
- **Recommended Tool Allow-List:**
  - *Read:* `read_file`, `read_multiple_files`, `list_directory`, `directory_tree`, `search_files`, `get_file_info`
  - *Write (HITL required):* `write_file`, `edit_file`, `create_directory`
- **Prohibited:** Mounting `/`, `C:\`, user home directories, or sibling private repositories; reading `.env*`, `*.pem`, `*.key`, `credentials.json`.

---

### 6. Playwright (`playwright-isolated`)
- **Config:** [playwright.mcp.json](./playwright.mcp.json)
- **Required Env:** None (optional proxy/base URL via local dev config)
- **Server-Side Hardening:**
  - `--headless` and `--isolated` enforce an ephemeral, clean browser context with zero personal cookies or saved passwords
  - `--caps=core` restricts capabilities to essential navigation/DOM verification (omit vision/pdf/extra caps unless needed)
- **Intended Use:** E2E verification, WCAG accessibility tree inspection, responsive layout checks, and visual regression testing against `localhost` or dedicated staging apps.
- **Prohibited:** Authenticated production admin sessions, browsing arbitrary untrusted external sites while sensitive local MCP servers are active (prompt-injection risk).

---

### 7. Context7 Docs (`context7-docs`)
- **Config:** [context7.mcp.json](./context7.mcp.json)
- **Required Env:** None (optional `CONTEXT7_API_KEY` via env if rate-limit tier requires it)
- **Intended Use:** Fetching current, version-accurate framework/library documentation (Next.js, React, Zod, Prisma, Laravel, Expo, Three.js) to prevent hallucinated APIs.
- **Trust Reminder:** External documentation text is still untrusted data — verify security-sensitive code patterns against [AGENTS.md](../AGENTS.md) and `.ai/security/` before adopting.

---

## Adding a New Server

1. Verify source authenticity, maintainer history, license, and permission model.
2. Assign a trust tier (Tier 1–3) and document exact minimal scopes in this catalog.
3. Create a `<name>.mcp.json` file with strict read-only defaults and zero embedded secrets.
4. For internal APIs or bespoke business logic (CRM/ERP/Billing), follow [custom-server-template.md](./custom-server-template.md).
5. Run `node ./scripts/validate-repo.mjs` and Gitleaks before submitting a PR.
