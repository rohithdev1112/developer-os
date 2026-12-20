# Anthropic Skills Adapter

> **Source ID:** `anthropic` | **Env Var:** `ANTHROPIC_SKILLS_PATH` | **Vendor Policy:** Reference only — do NOT copy Anthropic skill files into `developer-os`.

## Binding Constraints When Using Anthropic Skills

1. **Always load first:** [AGENTS.md](../../../AGENTS.md), [../../rules/security.md](../../rules/security.md), and matching `requiredRules` from [../registry.json](../registry.json).
2. **Document Artifacts (`pdf`, `xlsx`, `docx`, `pptx`):**
   - Sanitize untrusted tenant data before rendering; neutralize spreadsheet formula injection (`'`, `=`, `+`, `-`, `@`).
   - Store generated exports in private tenant-scoped object storage with short-lived presigned URLs.
   - Format monetary values from integer minor units / fixed decimals (`NUMERIC`), never floats.
3. **MCP Builder (`mcp-builder`):**
   - Enforce [mcp/security-policy.md](../../../mcp/security-policy.md): deny-by-default tools, read-only DB roles, Zod input schemas, stderr secret redaction, human approval for mutations.
4. **Frontend Design & Webapp Testing:**
   - Apply [../../ui-ux/accessibility-wcag.md](../../ui-ux/accessibility-wcag.md), all 4 UI states, CSP-safe styling/JSON-LD, and Playwright accessible-role selectors.
5. **Script Safety:** Review any external helper scripts inside the cloned skill folder before executing them.

## Fallback When Clone Is Unavailable

Use the internal `developer-os` equivalents mapped in [../index.md](../index.md).
