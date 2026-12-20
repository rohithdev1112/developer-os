# MCP 4-Tier Permission Model

> **Purpose:** Operational classification of tools across the 12 common MCP servers in [./registry.json](./registry.json).  
> **Policy Alignment:** Complements risk classes (`Class R`, `Class W`, `Class D`) and prompt-injection rules in [../../mcp/security-policy.md](../../mcp/security-policy.md). Security always overrides convenience.

---

## 1. Permission Tier Definitions

| Tier | Policy Behavior | Approval Mode |
|---|---|---|
| **`read-only`** | Non-mutating reads against scoped, non-secret, non-PII resources with timeouts and output limits | Task-scoped allow (server still starts disabled) |
| **`scoped-write`** | Bounded mutations strictly inside local workspace, ephemeral browser, or isolated scratch state | Confirm on first use or per session; prefer per-call review in shared repos |
| **`hitl-approval`** | External side effects, shared state mutations, container/repo actions, or cross-boundary chaining | **Explicit human-in-the-loop approval on every single call** |
| **`forbidden`** | High-blast-radius, destructive, credential-exposing, or Lethal-Trifecta operations | **Blocked unconditionally** — enforce at OS/DB/API layer |

---

## 2. 12-Server Permission Matrix

| Server ID | `read-only` | `scoped-write` | `hitl-approval` | `forbidden` |
|---|---|---|---|---|
| **`filesystem`** | `read_file`, `read_multiple_files`, `list_directory`, `directory_tree`, `search_files`, `get_file_info` | `write_file`, `edit_file`, `create_directory` (jailed to active repo `src/`, `docs/`, `tests/`) | Deleting/moving files, editing CI/security configs (`.github/`, `AGENTS.md`, auth/billing code) | Accessing `/`, `C:\`, `~`, `~/.ssh`, `~/.aws`, `.env*`, `*.pem`, `*.key`, `.git/config`, sibling private repos |
| **`git`** | `git_status`, `git_diff`, `git_log`, `git_show`, `git_branch` (list) | `git_add` (explicit paths), `git_checkout` (local feature branch) | `git_commit`, `git_reset`, `git_rebase`, `git_cherry_pick`, `git_merge` | `git push --force`, rewriting shared history, modifying hooks/config to bypass signing or checks |
| **`github`** | `get_file_contents`, `list_issues`, `get_issue`, `list_pull_requests`, `get_pull_request`, `get_pull_request_files`, `search_code`, `search_issues` | Saving local draft text/reviews before submission | `create_issue`, `add_issue_comment`, `create_pull_request`, `create_pull_request_review`, updating labels | Org admin actions, `delete_repository`, merging to `main` without review, reading repo secrets, force-push |
| **`postgresql`** | `SELECT` / non-mutating `EXPLAIN` on non-PII dev or anonymized staging replica (`mcp_readonly`) | None (strictly disabled) | Running approved read-only schema diagnostics on masked staging snapshots | Primary prod writers, `INSERT`, `UPDATE`, `DELETE`, `DROP`, `ALTER`, `TRUNCATE`, `COPY`, `GRANT`, `BYPASSRLS`, mutating CTEs |
| **`mysql`** | `SELECT` on non-PII dev or anonymized staging replica (`mcp_readonly`, `max_execution_time`) | None (strictly disabled) | Running approved read-only queries against masked staging replicas | `root` user, `INSERT`, `UPDATE`, `DELETE`, `DROP`, `ALTER`, `FILE`, `SUPER`, unencrypted remote links |
| **`docker`** | `ps`, `images`, `logs` (redacted), `inspect` (env scrubbed), `stats` | Starting/stopping isolated local dev compose service defined in repo | `build`, `exec` inside dev container, pruning unused local caches/volumes | Mounting host `/` or sensitive paths, `--privileged`, exposing prod Docker socket, `docker push` to prod registry |
| **`playwright`** | DOM/accessibility snapshot, screenshot, console/network read against `localhost` or test staging | Form fills, clicks, and navigation inside ephemeral `--isolated` context on `localhost` | Submitting forms/flows against shared staging environments or downloading files | Reusing personal logged-in Chrome profile, prod admin sessions, accessing `169.254.169.254` or internal RFC1918 admin UIs |
| **`browser`** | Reading public documentation or approved test URLs in isolated sandbox | Navigating pages/tabs in ephemeral context | Following redirects to non-allow-listed domains or authenticating into staging apps | Browsing untrusted arbitrary sites while privileged local/DB/GitHub write tools are enabled (Lethal Trifecta) |
| **`figma`** | Reading file metadata, frames, layout specs, design tokens, variables, and exporting preview assets | None (design source remains read-only) | Exporting assets into repository directories or overwriting design tokens | Editing/deleting production design system libraries, org billing/team member administration |
| **`context7`** | `resolve-library-id`, `query-docs` for framework and package documentation | None | None required for pure doc lookups (treat output as untrusted data) | Sending proprietary source code, secrets, PII, or internal URLs inside doc query strings |
| **`memory`** | Searching/reading project-scoped non-sensitive memory entities and architecture decisions | Creating/updating non-secret session notes or repo conventions inside local store | Bulk deletion or overwriting canonical decision records | Storing credentials, tokens, passwords, raw PII, customer data, or bypassing `AGENTS.md` rules |
| **`sequential-thinking`** | Structured step-by-step reasoning and hypothesis branching (no external I/O) | None | None (local reasoning scratchpad only) | Passing raw secrets/PII into thought traces persisted in external telemetry logs |

---

## 3. Tier Elevation & De-escalation Rules

1. **Default Floor:** Every server template starts disabled (`defaultEnabled: false`) and scoped to its lowest viable permission tier.
2. **No Silent Promotion:** Moving a server from `read-only` to `scoped-write` or `hitl-approval` requires updating the server's manifest, verifying resource-layer enforcement, and team lead sign-off (see [./server-onboarding-guide.md](./server-onboarding-guide.md)).
3. **Side-Effect Chaining Gate:** Whenever the agent reads content from an untrusted source (`github` issues/PRs, `browser`, `playwright`, `context7`, SQL rows) and proposes a `scoped-write` or `hitl-approval` action, **force explicit human approval** showing exact target and payload.
4. **Lethal Trifecta Prevention:** Do not keep a private-data server (`filesystem` on sensitive code, `postgresql`, `mysql`), an untrusted-input server (`browser`, public `github`), and an outbound-mutation sink (`github` write, `playwright` submit) auto-approved in the same session.
