# Agent Selection Guide

> **Authority:** Inherits [../../AGENTS.md](../../AGENTS.md) and [./provider-abstraction.md](./provider-abstraction.md).  
> **Scope:** Deterministic selection of primary and fallback AI agents based on task risk, scope, latency tolerance, data privacy, and required capabilities.  
> **Companion Specs:** [./capability-matrix.md](./capability-matrix.md) · [./agent-routing-workflows.md](./agent-routing-workflows.md) · [./ai-review-workflow.md](./ai-review-workflow.md)

---

## 1. Selection Axes

Evaluate every task across five axes **before** assigning an agent:

| Axis | Tiers | Key Constraint |
|---|---|---|
| **Risk** | `Low` (docs/copy/lint) · `Medium` (UI/CRUD/tests) · `High` (auth, API contracts, concurrency) · `Critical` (billing/ledger, RLS/multi-tenancy, prod migrations, crypto) | `High`/`Critical` require independent cross-model review |
| **Scope** | `Micro` (1 file) · `Slice` (1 vertical slice, 2–8 files) · `Cross-Module` (multiple modules/contracts) · `Repo-Wide` (audits, migrations, architecture) | Match agent context class (`S`/`M`/`L`/`XL`) |
| **Latency** | `Realtime` (<1 min interactive) · `Interactive` (1–10 min) · `Async` (background/PR/batch) | Fast IDE loops vs deep terminal agents |
| **Privacy** | `Public` · `Internal-Code` · `Regulated/Restricted` (PII/PCI/HIPAA/air-gapped) | `Regulated/Restricted` mandates approved enterprise ZDR or local/offline agent |
| **Verification Needs** | `Static-only` · `Unit/Integration` · `Real-DB/Container` · `Browser/E2E` | Requires `shell_exec` and/or scoped MCP |

---

## 2. Primary + Fallback Selection Matrix

| Task Profile | Risk | Scope | Latency | Privacy | Primary Agent Class (Default Pick) | Secondary / Fallback | Required Reviewer Independence |
|---|---|---|---|---|---|---|---|
| Repo-wide audit, RFC/C4 architecture, multi-module design | High | Repo-Wide | Async | Internal | **XL-context agent** (Gemini) | Claude Code → Codex CLI | Different model family for final ADR critique |
| Auth, RBAC/ABAC, multi-tenant RLS, billing/double-entry ledger | Critical | Slice / Cross-Module | Interactive | Internal | **Deep reasoning CLI** (Claude Code) | Codex CLI → Gemini | Mandatory independent model (`Gemini` or `Codex CLI`) |
| Zero-downtime DB migration (Expand-Contract) | Critical | Cross-Module | Async | Internal | **Deep reasoning CLI** (Claude Code) | Gemini → Codex CLI | Mandatory independent DB/security review |
| GitHub issue-to-PR vertical slice & CI triage | Medium | Slice | Async | Internal | **GitHub-native agent** (GitHub Copilot Agent) | Codex CLI → Claude Code | Human + independent rubric pass |
| Interactive React / Next.js / Tailwind / 3D UI iteration | Low–Medium | Slice | Realtime | Internal | **Flow IDE agent** (Cursor or Windsurf) | Cline → Roo Code | Accessibility + CWV check; cross-agent PR review for logic |
| React Native screen, offline sync, native bridge fix | Medium–High | Slice | Interactive | Internal | **IDE/CLI hybrid** (Cursor or Claude Code) | Gemini → Roo Code | Device/runtime verification mandatory |
| Surgical git-tracked refactoring / single-module cleanup | Medium | Micro / Slice | Interactive | Internal | **Diff-first CLI** (Aider) | Codex CLI → Claude Code | Characterization tests green before & after |
| Reproducible root-cause bug fix (API/backend/worker) | Medium–High | Slice | Interactive | Internal | **CLI shell agent** (Claude Code or Codex CLI) | Aider → Roo Code | Regression test fail-before/pass-after proof |
| Headless CI patch / deterministic lint-type-test repair | Low–Medium | Micro / Slice | Async | Internal | **CLI agent** (Codex CLI) | Aider → Copilot Agent | Automated CI matrix green |
| Human-gated Plan→Act sensitive edits (cost/model control) | Medium–High | Slice | Interactive | Internal | **Gated VS Code agent** (Cline or Roo Code) | Aider → Claude Code | Explicit human diff approval per step |
| Air-gapped / strict data-residency / local-only coding | Any | Micro / Slice | Realtime–Interactive | Regulated / Restricted | **Offline-native agent** (Continue.dev or Aider) | Roo Code / Cline (local model) | Local peer/human review; zero external egress |
| Documentation sync, ADR formatting, link audit | Low | Cross-Module | Async | Internal | **XL-context or CLI** (Gemini or Codex CLI) | Copilot Agent → Aider | Automated link & repo validation script |
| Independent cross-model security/PR review | High–Critical | Diff / PR | Async | Internal | **Opposite family from author** (Codex CLI / Gemini / Claude Code) | Roo Code (distinct model) | MUST NOT share author model family |

---

## 3. Hard Override Rules (Non-Negotiable)

1. **Privacy Overrides Convenience (`MUST`).** If a task involves secrets, live PII, regulated production datasets, or air-gapped networks, cloud agents lacking approved Zero Data Retention (ZDR) MUST NOT be selected. Route to Continue.dev, Aider, Roo Code, or Cline backed by approved local/on-prem inference — and strip all real PII/secrets regardless ([../../.ai/security/secrets.md](../../.ai/security/secrets.md)).
2. **Scope Exceeds Context (`MUST`).** Never assign a `Repo-Wide` migration or cross-module audit directly to an `S`/`M` context agent without first decomposing it via [./task-decomposition-workflows.md](./task-decomposition-workflows.md).
3. **Critical Risk Requires Two Voices (`MUST`).** For `Critical` tasks (auth, RLS, billing/ledger, cryptography, destructive/irreversible data operations), the authoring agent MUST NOT serve as sole reviewer ([./ai-review-workflow.md](./ai-review-workflow.md)).
4. **Skill Routing Alignment (`SHOULD`).** After selecting the agent, load the matching domain skill bundle via [../../.ai/skills/routing-matrix.md](../../.ai/skills/routing-matrix.md) so the agent receives exact domain invariants.
5. **Cost & Latency Proportionality (`SHOULD`).** Do not invoke an `XL` reasoning agent for single-line formatting, typo fixes, or deterministic codemods when a formatter/linter or lightweight CLI/local model achieves equivalent verified accuracy.

---

## 4. Fallback Escalation Order

When the primary pick fails, hits quota, or loses context fidelity, step to the next tier using [./agent-routing-workflows.md](./agent-routing-workflows.md):
- **Quota / Outage:** Swap to same-capability cross-vendor fallback from Section 2 using a structured handoff ([./session-handoff-workflow.md](./session-handoff-workflow.md)).
- **Reasoning / Thrashing Failure:** Escalate from `S/M` local/IDE agent → `L/XL` reasoning CLI (Claude Code / Gemini / Codex CLI) with failing reproduction artifacts attached.
- **Data Boundary Triggered:** Immediately downgrade/move to `Native` offline agent or halt and sanitize inputs.

---

## 5. Verification Gate

- Every task assignment records risk tier, privacy tier, primary agent, and planned reviewer independence for `High`/`Critical` PRs.
- No cloud agent is selected for `Regulated/Restricted` data without documented ZDR approval.

---

## 6. Cross-References

- Capability definitions: [./capability-matrix.md](./capability-matrix.md)
- Escalation & fallback state machine: [./agent-routing-workflows.md](./agent-routing-workflows.md)
- Handoff protocol: [./session-handoff-workflow.md](./session-handoff-workflow.md)
- Cross-model review gate: [./ai-review-workflow.md](./ai-review-workflow.md)
- Skill routing matrix: [../../.ai/skills/routing-matrix.md](../../.ai/skills/routing-matrix.md)
