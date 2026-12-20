# Skill Routing Matrix

> **Purpose:** Deterministic mapping from incoming engineering task → primary skill ecosystem + mandatory `developer-os` rule gates. Load **only** the matching skills to preserve context quality.

---

## Task → Skill → Mandatory Gates

| Task Type | Primary Skill Ecosystem | Secondary Skill | Mandatory `.ai/rules/` Gates |
|---|---|---|---|
| Architecture spec / ADR / RFC | **Anthropic Skills** | CaldoAI Skills | `coding.md`, `security.md`, `database.md` |
| Executive docs / reports (PDF/DOCX/XLSX) | **Anthropic Skills** | — | Data accuracy, PII redaction |
| MCP server / tool authoring | **Anthropic Skills** | — | `security.md`, `typescript.md` / `nodejs.md` |
| High-craft marketing / landing page | **UI UX Pro Max Skills** | Emilkowalski Skills | `tailwind.md`, `nextjs.md`, `performance.md` |
| SaaS / CRM / ERP / Billing dashboard UI | **UI UX Pro Max Skills** | Emilkowalski Skills | `react.md`, `tailwind.md`, `security.md` |
| Transitions, drawers, modals, hover/press polish | **Emilkowalski Skills** | UI UX Pro Max Skills | `tailwind.md`, `performance.md` (GPU-only + reduced motion) |
| Interactive 3D / WebGL hero or configurator | **UI UX Pro Max Skills** | Emilkowalski Skills | `three-d.md`, `performance.md`, `react.md` |
| Full-stack feature scaffold & vertical slice | **CaldoAI Skills** | Anthropic Skills | `security.md`, `typescript.md`, `api.md`, `database.md`, `testing.md` |
| Automated PR / security / architecture review | **CaldoAI Skills** | Anthropic Skills | `security.md`, `forbidden-patterns.md` |
| React Native mobile UI & gesture flows | **Emilkowalski Skills** | UI UX Pro Max Skills | `react-native.md`, `security.md`, `performance.md` |
| PHP 8.3+ / Laravel domain module | **CaldoAI Skills** | — | `php.md`, `security.md`, `database.md`, `testing.md` |
| Test strategy, eval harness, E2E suites | **Anthropic Skills** | CaldoAI Skills | `testing.md`, `security.md` |

---

## Conflict Resolution Rules

1. **Motion vs Accessibility:** Emilkowalski timing/spring rules **always** yield to `prefers-reduced-motion: reduce` and WCAG 2.2 AA focus/keyboard requirements.
2. **Aesthetics vs Performance:** UI UX Pro Max rich visuals **always** yield to Core Web Vitals budgets (`LCP <= 2.5s`, `INP <= 200ms`, `CLS <= 0.1`) in [../rules/performance.md](../rules/performance.md).
3. **Scaffolding Speed vs Security:** CaldoAI rapid vertical slices **always** ship with Zod/FormRequest validation, server-side authz, tenant scoping, and real DB tests on pass 1.
