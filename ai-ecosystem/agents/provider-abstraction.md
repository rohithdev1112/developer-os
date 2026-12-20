# Provider & Vendor Abstraction Specification

> **Authority:** Inherits [../../AGENTS.md](../../AGENTS.md), [../../.ai/standards/base-contract.md](../../.ai/standards/base-contract.md), and [../../architecture/adr/0001-universal-agents-contract.md](../../architecture/adr/0001-universal-agents-contract.md).  
> **Scope:** Decoupling repository engineering standards, workflows, memory, and verification gates from any single LLM vendor, IDE, or CLI agent.  
> **Companion Specs:** [./capability-matrix.md](./capability-matrix.md) · [./agent-selection-guide.md](./agent-selection-guide.md) · [./agent-routing-workflows.md](./agent-routing-workflows.md)

---

## 1. Architectural Principle

Repository governance MUST NOT depend on proprietary prompt syntax, vendor-specific memory stores, closed plugin formats, or single-model reasoning quirks. Every AI agent operates as a replaceable **execution adapter** bound to one canonical **repository contract**.

```mermaid
flowchart TB
    Contract["Canonical Contract (AGENTS.md + .ai/ + architecture/ + automation/)"]
    Cap["Capability Interface (Rules · Context · Tools · MCP · Verification)"]
    A1["Adapter Layer (GEMINI.md · CLAUDE.md · COPILOT.md · CURSOR.md · WINDSURF.md)"]
    A2["Adapter Layer (ROO.md · CLINE.md · CODEX.md · AIDER.md · CONTINUE.md)"]
    Runtime["Model / Provider Runtime (Cloud API · Enterprise Proxy · Local Model)"]

    Contract --> Cap
    Cap --> A1
    Cap --> A2
    A1 --> Runtime
    A2 --> Runtime
```

---

## 2. Three-Layer Abstraction Model

| Layer | Repository Artifacts | Responsibility | Change Cadence |
|---|---|---|---|
| **Contract Layer** | `AGENTS.md`, `.ai/rules/`, `.ai/security/`, `.ai/standards/`, `.ai/memory/`, `architecture/adr/` | Invariants, precedence, security gates, domain rules, verification commands | Low — requires ADR / PR review |
| **Capability Interface** | [./capability-matrix.md](./capability-matrix.md), [../../.ai/skills/routing-matrix.md](../../.ai/skills/routing-matrix.md), [../../mcp/README.md](../../mcp/README.md) | Declares abstract capabilities (`rule_loading`, `file_edit`, `shell_exec`, `mcp_client`, `subagent_spawn`, `local_mode`) | Medium — updated when tool classes evolve |
| **Adapter Layer** | [../../GEMINI.md](../../GEMINI.md), [../../CLAUDE.md](../../CLAUDE.md), [../../COPILOT.md](../../COPILOT.md), [../../CURSOR.md](../../CURSOR.md), [../../WINDSURF.md](../../WINDSURF.md), [../../ROO.md](../../ROO.md), [../../CLINE.md](../../CLINE.md), [../../CODEX.md](../../CODEX.md), [../../AIDER.md](../../AIDER.md), [../../CONTINUE.md](../../CONTINUE.md) | Maps canonical contract into each tool's native discovery path and execution mechanics | Low — thin pointers only |

---

## 3. Normative Abstraction Rules

1. **Single Source of Truth (`MUST`).** All engineering rules, forbidden patterns, security controls, and workflow gates MUST live in the Contract Layer. Adapter files MUST link to canonical files rather than copy rule prose.
2. **Thin Adapter Budget (`MUST`).** Adapter files SHOULD stay concise and contain only: authority pointer, native loading/grounding mechanics, tool-specific execution notes, and completion contract.
3. **Capability-Based Routing (`MUST`).** Workflows in this directory MUST specify required *capabilities* (e.g., `shell_exec`, `multi_file_edit`, `offline_local`, `independent_model`) rather than hard-coding a vendor name as a mandatory dependency.
4. **Provider-Neutral Schemas (`MUST`).** Checkpoints, handoffs, review verdicts, and memory entries MUST use plain Markdown, JSON, or YAML committed or portable across tools — never opaque vendor thread IDs as the sole record.
5. **Graceful Degradation (`MUST`).** When a tool lacks an optional capability (e.g., no native subagents or no MCP client), it MUST follow the documented manual/sequential fallback defined in [./agent-routing-workflows.md](./agent-routing-workflows.md) without waiving security or verification gates.
6. **Zero Proprietary Lock-In in CI (`MUST NOT`).** Merge gates (`lint`, `typecheck`, `test`, `build`, secret scan, repo validation) MUST run deterministically via vendor-neutral scripts in [../../automation/scripts/README.md](../../automation/scripts/README.md) and [../../scripts/validate-repo.mjs](../../scripts/validate-repo.mjs), independent of whichever agent wrote the diff.
7. **Model Diversity for High-Risk Gates (`SHOULD`).** Changes touching auth, tenancy, billing, cryptography, or irreversible migrations SHOULD be reviewed by an independent model family per [./ai-review-workflow.md](./ai-review-workflow.md).

---

## 4. Abstract Adapter Contract Interface

Every compliant agent adapter MUST satisfy the following logical contract (YAML specification schema; not executable code):

```yaml
adapter_contract:
  id: "<lowercase-agent-slug>"
  adapter_file: "<REPO_ROOT>/<AGENT>.md"
  contract_entry: "AGENTS.md"
  precedence_compliance: true          # Obeys AGENTS.md Section 2 precedence order
  capability_declarations:
    rule_loading: "auto | explicit | manual"
    context_window_class: "XL | L | M | S-local"
    file_edit_mode: "patch | whole_file | diff_only"
    shell_execution: "native | sandboxed | manual_confirm | none"
    mcp_support: "native | plugin | cli_bridge | none"
    subagent_orchestration: "native | mode_based | none"
    offline_local_models: "native | via_provider | limited | none"
  security_bindings:
    respects_mcp_policy: "mcp/security-policy.md"
    excludes_secrets_from_context: true
    never_bypasses_ci_gates: true
  fallback_adapter_id: "<alternate-agent-slug>"
```

---

## 5. Adapter Onboarding & Drift Prevention

When adding or upgrading an AI tool in the repository:
1. Create a thin root adapter referencing [../../AGENTS.md](../../AGENTS.md) — never duplicate `.ai/rules/` or `.ai/security/`.
2. Register the tool's capabilities in [./capability-matrix.md](./capability-matrix.md) and routing tiers in [./agent-selection-guide.md](./agent-selection-guide.md).
3. Sync thin IDE/dotfile mirrors using [../../scripts/sync-ai-config.ps1](../../scripts/sync-ai-config.ps1) / [../../scripts/sync-ai-config.sh](../../scripts/sync-ai-config.sh) when supported by the tool.
4. Validate all links and structural invariants with [../../scripts/validate-repo.mjs](../../scripts/validate-repo.mjs).
5. **Deprecation Gate:** Removing an adapter MUST NOT delete or alter any Contract Layer invariant, workflow, or CI check.

---

## 6. Verification Gate

- Adapter file exists, links cleanly to [../../AGENTS.md](../../AGENTS.md), and contains zero duplicated security/rule blocks.
- Tool is present in [./capability-matrix.md](./capability-matrix.md) with accurate capability flags (no speculative claims).
- At least one non-same-vendor fallback exists for every workflow tier in [./agent-selection-guide.md](./agent-selection-guide.md).

---

## 7. Cross-References

- Canonical contract: [../../AGENTS.md](../../AGENTS.md)
- ADR-0001 (universal contract): [../../architecture/adr/0001-universal-agents-contract.md](../../architecture/adr/0001-universal-agents-contract.md)
- Core MCP security policy: [../../mcp/security-policy.md](../../mcp/security-policy.md)
- External skill registry & routing: [../../.ai/skills/routing-matrix.md](../../.ai/skills/routing-matrix.md)
- Ecosystem overview: [../README.md](../README.md)
