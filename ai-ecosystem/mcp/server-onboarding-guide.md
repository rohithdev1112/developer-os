# MCP Server Onboarding Guide

> **Purpose:** Mandatory vetting, pinning, sandboxing, secret-scoping, and approval workflow before adding or enabling any MCP server in a Developer OS workspace.  
> **Policy Baseline:** All steps enforce [../../mcp/security-policy.md](../../mcp/security-policy.md).

---

## Onboarding Gates Overview

```mermaid
flowchart LR
    G1["1. Source Vetting & Trust Tier"] --> G2["2. Version / Digest Pinning"]
    G2 --> G3["3. Sandbox & Transport Hardening"]
    G3 --> G4["4. Least-Privilege Role & Secrets"]
    G4 --> G5["5. Prompt-Injection Audit"]
    G5 --> G6["6. ADR & Approval Gate"]
    G6 --> G7["7. Registry & Validation Check"]
```

---

## Step 1 — Source Vetting & Trust Tier Assignment

1. Verify the official upstream repository, maintainer reputation, license, commit activity, and open security advisories.
2. Assign a trust tier aligned with [../../mcp/security-policy.md](../../mcp/security-policy.md) (`tier-1`, `tier-2`, or `tier-3`). Reject `tier-4` (unreviewed random registries, unpinned Git URLs, closed binaries).
3. Inspect `package.json` / build scripts for unexpected `postinstall`, `preinstall`, network downloads, or broad filesystem access.
4. For internal/custom servers, follow [../../mcp/custom-server-template.md](../../mcp/custom-server-template.md).

---

## Step 2 — Exact Version or Container Digest Pinning

- **Never** leave floating tags (`@latest`, unpinned `npx -y <pkg>`, `:latest` Docker tags) in shared team repos or CI.
- Pin exact npm semver (`<pkg>@x.y.z`), commit the lockfile, or pin container images by immutable SHA-256 digest (`image@sha256:<DIGEST>`).
- Record the pinned artifact and rationale in the project's manifest (based on [./manifest-template.json](./manifest-template.json)).

---

## Step 3 — Sandbox & Transport Configuration

- **Prefer `stdio`** for single-developer local tools; use **Streamable HTTP** only with TLS 1.3, OAuth 2.1/mTLS, and strict `Origin` header validation.
- **Containerize** Tier 2 community servers, database connectors, and `docker`-adjacent tools with:
  - `--read-only` root filesystem
  - `--cap-drop=ALL`
  - `--security-opt=no-new-privileges`
  - Non-root UID/GID and explicit CPU/memory caps
- **Scrub ambient env:** Never forward full shell environments (`AWS_*`, SSH sockets, unrelated `.env` files) into server subprocesses.
- **Bound egress:** Block `169.254.169.254` and private RFC1918 ranges unless targeting an explicitly approved local test service.

---

## Step 4 — Read-Only Role Provisioning & Secret Scoping

- **Databases (`postgresql`, `mysql`):** Create a dedicated `mcp_readonly` role with `SELECT`-only grants, query timeouts, connection limits, and masked views for PII columns (exact SQL lives in [../../mcp/security-policy.md](../../mcp/security-policy.md)).
- **APIs (`github`, `figma`):** Use fine-grained, repository- or project-scoped tokens with ≤ 90-day expiration. Never use org-admin or personal full-access tokens.
- **Injection syntax:** Reference credentials solely via `${env:VAR}` or interactive client prompts (`${input:id}`). Never store literal values in JSON, TOML, or YAML templates.

---

## Step 5 — Prompt-Injection & Tool-Surface Audit

1. Enumerate every exposed tool and classify it under [./permission-model.md](./permission-model.md) (`read-only`, `scoped-write`, `hitl-approval`, `forbidden`).
2. Disable unused or destructive tools inside server flags or client allow-lists.
3. Run a **Lethal Trifecta check**: confirm this server cannot be auto-chained with both (a) sensitive data reads and (b) untrusted external inputs plus outbound mutation sinks.
4. Verify tool descriptions contain no hidden prompt instructions or overly broad wildcard claims.

---

## Step 6 — ADR & Approval Gate

- Create a brief ADR under `architecture/adr/` for any new `tier-2` or `tier-3` server, any remote Streamable HTTP endpoint, or any server elevated above `read-only`.
- Capture: business justification, data classification, resource scope, pinned version/digest, rollback procedure, named owner, and security reviewer sign-off.
- Keep `defaultEnabled: false` in the shared template; activation is always opt-in per developer session or task.

---

## Step 7 — Register & Validate

1. Copy [./manifest-template.json](./manifest-template.json) and complete all required fields (`capabilities`, `permissions`, `envSchema`, `security`, `audit`).
2. Add the server entry to [./registry.json](./registry.json) with `defaultEnabled: false` and place its portable config under `./servers/<id>.json`.
3. Validate JSON syntax, schema conformance, Markdown links, and secret hygiene:

```bash
node ./scripts/validate-repo.mjs
```

4. Smoke-test the server in an isolated sandbox using a non-privileged test credential and confirm `stderr` logs contain zero secrets before merging.
