# ADR-0001: Universal `AGENTS.md` Single-Source AI Contract

- **Status:** Accepted
- **Date:** 2026-04-01
- **Decision Makers:** Developer OS Architecture Owners
- **Domain / Scope:** AI Governance, Developer Tooling, Cross-Repository Standards
- **Related Links:** [AGENTS.md](../../AGENTS.md), [CLAUDE.md](../../CLAUDE.md), [GEMINI.md](../../GEMINI.md), [COPILOT.md](../../COPILOT.md)

---

## 1. Context & Problem Statement

Engineering teams use multiple AI coding agents concurrently (Claude Code, Gemini / Antigravity, GitHub Copilot, Cursor, Codex, and custom MCP agents). Maintaining separate, unlinked rule files for each vendor causes **instruction drift**, conflicting security guidance, duplicated maintenance, and silent omission of non-negotiable gates (e.g., RLS isolation, decimal money arithmetic, RFC 9457 errors).

## 2. Decision Drivers

- Single canonical source of truth for engineering, architecture, and security rules.
- Explicit conflict-resolution precedence when repo-level, domain-level, and tool-level instructions overlap.
- Small, focused context loading (avoid flooding context windows with irrelevant stack guides).
- Portability across every derived project bootstrapped from Developer OS.

## 3. Considered Options

1. **Option A — Separate independent rule files per AI vendor:** Easy initially, guarantees drift and contradictory rules over time.
2. **Option B — One massive monolithic prompt file containing every stack guide:** Exceeds optimal context focus and increases noise/hallucination on single-stack tasks.
3. **Option C — Canonical `AGENTS.md` + thin vendor adapters + lazy-loaded `.ai/` navigation map:** Single authority with minimal tool-specific wrappers.

## 4. Decision Outcome

Chosen option: **Option C — Canonical `AGENTS.md` + thin vendor adapters + modular `.ai/` knowledge base**.

- `AGENTS.md` is the **sole authoritative contract** for operating principles, precedence, non-negotiable gates, and forbidden patterns.
- `CLAUDE.md`, `GEMINI.md`, `COPILOT.md`, and `.github/copilot-instructions.md` act strictly as **thin adapters** referencing `AGENTS.md` and specifying only tool-native workflow nuances. They must never weaken or override a security or correctness gate in `AGENTS.md`.
- Deep stack, domain, and security specifications live under `.ai/` and are loaded selectively via the navigation map in `AGENTS.md`.
- Precedence order is fixed: Direct user task (safe) → Project `AGENTS.md`/ADR → Security rules → Stack rules → Universal standards → Tool adapters. **Security always overrides convenience.**

## 5. Consequences

### Positive
- Zero duplicated rule edits across vendors; updating one policy propagates consistently to all agents.
- Deterministic onboarding for both human engineers and AI agents.
- Cleaner context utilization through targeted `.ai/` lookup.

### Negative / Trade-Offs
- Requires automated repository validation (`scripts/validate-repo.mjs`) to ensure adapter links and `.ai/` paths never go stale.
- Teams adopting a new tool must create a thin adapter rather than pasting standalone prompts.

## 6. Verification & Enforcement

- CI runs `node ./scripts/validate-repo.mjs --links` to verify all internal links across `AGENTS.md`, adapters, and `.ai/`.
- PR reviews reject any adapter edit that contradicts or weakens `AGENTS.md` without a superseding ADR.
