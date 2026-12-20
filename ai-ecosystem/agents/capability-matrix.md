# AI Agent Capability Matrix (10 Supported Agents)

> **Authority:** Inherits [../../AGENTS.md](../../AGENTS.md) and [./provider-abstraction.md](./provider-abstraction.md).  
> **Scope:** Vendor-neutral capability comparison of all 10 supported coding agents in `developer-os` for deterministic routing, fallback planning, and honest limitation tracking.  
> **Companion Specs:** [./agent-selection-guide.md](./agent-selection-guide.md) · [./agent-routing-workflows.md](./agent-routing-workflows.md) · [./context-loading-strategy.md](./context-loading-strategy.md)

---

## 1. Capability Class Legend

| Dimension | Values & Definitions |
|---|---|
| **Repo Rules** | `Auto`: loaded automatically by IDE/CLI from root/dotfile · `Explicit`: loaded via config flag/include · `Manual`: user must attach/reference adapter |
| **Context Window Class** | `XL` (≥500k tokens typical / multi-module full reads) · `L` (128k–500k) · `M` (32k–128k, aggressive tiering needed) · `S-L` (model-dependent; local models often 8k–64k) |
| **Subagents** | `Native`: built-in isolated subagent spawning · `Modes`: role/mode switching without isolated contexts · `None`: single sequential agent loop |
| **MCP** | `Native`: first-class client config · `Extension`: supported via IDE/plugin layer · `Partial`: depends on host/CLI build or wrapper · `None`: no native MCP client (use CLI/manual) |
| **Shell / Edit** | `Full (CLI)` / `Full (IDE)`: multi-file edits + terminal execution (subject to approval/sandbox policy) · `Diff-first`: emphasizes git-tracked surgical diffs |
| **PR Review** | `Strong`: strong multi-file + rubric + diff reasoning · `Good`: solid with explicit rubric attached · `Scoped`: best for targeted diffs |
| **Offline / Local** | `Native`: designed for local OpenAI-compatible/Ollama endpoints · `Configurable`: supports custom base URL / local provider · `Limited`: cloud-first with narrow/no offline workflow · `None`: cloud service required |

> **Accuracy Invariant:** Vendor features evolve rapidly. This table classifies **architectural role and repository integration posture**, not pinned benchmark scores or transient pricing. Verify current client flags against the installed version before automating headless runs.

---

## 2. Full 10-Agent Capability Comparison

| # | Agent & Root Adapter | Repo Rules | Context Class | Subagents | MCP | Shell / Edit | PR Review | Offline / Local | Ideal Workload |
|---|---|---|---|---|---|---|---|---|---|
| 1 | **Gemini** ([../../GEMINI.md](../../GEMINI.md)) | Auto / Explicit (`GEMINI.md`, `AGENTS.md`) | `XL` | Native (workflow/subagent hosts) | Native (CLI/IDE hosts) | Full (CLI & IDE; sandboxed where supported) | Strong (broad cross-repo + full-module scans) | Limited (cloud-first) | Whole-module audits, large architecture/RFC synthesis, multi-file migrations, multimodal UI/spec analysis |
| 2 | **Claude Code** ([../../CLAUDE.md](../../CLAUDE.md)) | Auto (`CLAUDE.md` → `AGENTS.md`) | `L`–`XL` | Native (isolated subagents) | Native (`.mcp.json` / CLI) | Full (CLI; patch edits + terminal loops) | Strong (deep security, invariant & edge-case review) | Configurable (provider gateway/Bedrock/Vertex; not air-gapped local) | Complex backend/ledger/auth implementation, root-cause debugging, multi-step refactoring, strict PR/security audits |
| 3 | **GitHub Copilot Agent** ([../../COPILOT.md](../../COPILOT.md)) | Auto (`COPILOT.md` / `.github/copilot-instructions.md`) | `M`–`L` | Native (async PR/coding agent on GitHub) | Native (IDE & coding agent configs) | Full (IDE agent + PR branch runner) | Strong (native GitHub PR threads, checks, CI feedback) | Limited (cloud-hosted models) | GitHub-native PR workflows, issue-to-PR vertical slices, review comment triage, routine CI fixes |
| 4 | **Cursor** ([../../CURSOR.md](../../CURSOR.md)) | Auto (`.cursorrules` / `.cursor/` → `CURSOR.md`) | `M`–`L` | Modes / Background agent | Native (IDE MCP settings) | Full (IDE multi-file + terminal) | Good (diff + rubric attached) | Configurable (custom API endpoints; cloud-first indexing) | Interactive full-stack/UI iteration, rapid vertical-slice edits, visual-to-code refinement, tight edit-test loops |
| 5 | **Windsurf** ([../../WINDSURF.md](../../WINDSURF.md)) | Auto (`.windsurfrules` / `.windsurf/` → `WINDSURF.md`) | `M`–`L` | Modes (flow/cascade context) | Native (IDE MCP config) | Full (IDE multi-file + terminal) | Good (scoped multi-file diffs) | Limited (cloud-first) | Continuous flow-based feature development, IDE-guided debugging, multi-file frontend/API wiring |
| 6 | **Roo Code** ([../../ROO.md](../../ROO.md)) | Auto (`.roorules` / `.roo/` → `ROO.md`) | `S`–`XL` (BYO model) | Modes (custom Architect/Code/Debug/Orchestrator) | Native (VS Code MCP config) | Full (VS Code; diff + command approval) | Good (dedicated review mode + custom model) | Native (Ollama / LM Studio / local OpenAI-compatible) | Structured mode-gated workflows, BYO-model routing, cost-controlled edits, privacy-sensitive local/hybrid work |
| 7 | **Cline** ([../../CLINE.md](../../CLINE.md)) | Auto (`.clinerules` / `.cline/` → `CLINE.md`) | `S`–`XL` (BYO model) | Modes (Plan / Act) | Native (VS Code MCP config) | Full (VS Code; explicit step approval) | Good (with rubric in Plan mode) | Native (Ollama / LM Studio / local OpenAI-compatible) | Human-in-the-loop high-control edits, Plan→Act gated tasks, browser/MCP verification, local/enterprise proxy usage |
| 8 | **OpenAI Codex CLI** ([../../CODEX.md](../../CODEX.md)) | Auto (`AGENTS.md` / `CODEX.md`) | `L` | Native / Sandbox task delegation (version-dependent) | Native (CLI MCP config) | Full (CLI; sandboxed shell + patch edits) | Strong (structured diff audits & CI verification) | Configurable (OpenAI-compatible/enterprise endpoints; cloud-first) | Headless CI/terminal task execution, deterministic test-fix loops, surgical PR patches, cross-model second-opinion review |
| 9 | **Aider** ([../../AIDER.md](../../AIDER.md)) | Explicit (`--read AGENTS.md` / `.aider.conf.yml`) | `S`–`XL` (BYO model) | None (single CLI loop) | Partial / None (CLI-native; use shell tools) | Diff-first (git-native commits + `/test` `/lint`) | Scoped (strong on explicit repo-map diff review) | Native (Ollama / local OpenAI-compatible) | Tight git-native refactoring, surgical multi-file diffs, cost-efficient local/BYO-model edits, repeatable CLI scripting |
| 10 | **Continue.dev** ([../../CONTINUE.md](../../CONTINUE.md)) | Explicit (`.continue/` rules → `CONTINUE.md`) | `S`–`L` (BYO model) | None (IDE chat/edit/agent modes) | Native (IDE MCP config blocks) | Full (IDE edit/agent; model-dependent) | Scoped (inline + small PR diff checks) | Native (first-class Ollama / vLLM / air-gapped endpoints) | Air-gapped/on-prem enterprise dev, strict data-residency coding, fast local autocomplete + small surgical refactors |

---

## 3. Repository Integration Parity Rules

1. **Mandatory Rule Anchor (`MUST`).** Every agent used on this repository MUST load [../../AGENTS.md](../../AGENTS.md) directly or via its root adapter before generating code or architectural specs.
2. **Minimum Verification Parity (`MUST`).** Regardless of `Context Class` or `Subagents`, every agent MUST run the same verification commands before declaring completion (see [../../automation/scripts/README.md](../../automation/scripts/README.md)).
3. **MCP Least Privilege (`MUST`).** All agents with `MCP = Native` MUST adhere to deny-by-default permissions in [../../mcp/security-policy.md](../../mcp/security-policy.md).
4. **Local/BYO-Model Safety Floor (`SHOULD`).** When running `S-L` local models in Roo Code, Cline, Aider, or Continue.dev, scope tasks to single vertical slices per [./task-decomposition-workflows.md](./task-decomposition-workflows.md) and enforce strict Tier 0–2 context windows per [./context-loading-strategy.md](./context-loading-strategy.md).
5. **Independent Review Diversity (`SHOULD`).** Pair agents from *different* underlying model families for `BLOCKER`-sensitive reviews (e.g., Gemini ↔ Claude Code ↔ Codex CLI).

---

## 4. Capability Gap Compensations

| Missing / Limited Capability | Required Operational Compensation |
|---|---|
| `Subagents = None` (Aider, Continue.dev) | Execute Planner → Implementer → Verifier sequentially via [./prompt-chaining-workflows.md](./prompt-chaining-workflows.md); hand off review to a second agent |
| `MCP = Partial / None` (Aider, restricted CLIs) | Run approved read-only CLI checks (`git`, test runners, DB explain scripts) directly; never bypass [../../mcp/security-policy.md](../../mcp/security-policy.md) |
| `Context Class = S / M` | Apply aggressive Tier 0–2 progressive loading ([./context-loading-strategy.md](./context-loading-strategy.md)) and checkpoint early ([./context-compression-strategy.md](./context-compression-strategy.md)) |
| `Offline / Local = Limited / None` | Route restricted/air-gapped/PII-sensitive work exclusively to `Native` local agents (Continue.dev, Aider, Roo Code, Cline) with approved local models |

---

## 5. Verification Gate

- Every one of the 10 root adapters links cleanly on disk.
- Matrix updates accompany any new tool addition or deprecation PR.
- No workflow spec requires a vendor feature absent from the chosen fallback path.

---

## 6. Cross-References

- Abstraction contract: [./provider-abstraction.md](./provider-abstraction.md)
- Selection matrix: [./agent-selection-guide.md](./agent-selection-guide.md)
- Context loading budgets: [./context-loading-strategy.md](./context-loading-strategy.md)
- Core MCP catalog & policy: [../../mcp/server-catalog.md](../../mcp/server-catalog.md) · [../../mcp/security-policy.md](../../mcp/security-policy.md)
- Ecosystem overview: [../README.md](../README.md)
