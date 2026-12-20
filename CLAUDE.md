# CLAUDE.md — Claude Code Adapter

> **Single Source of Truth:** Read and strictly obey [AGENTS.md](./AGENTS.md). This file adapts universal rules specifically for Claude Code workflows, context management, and Anthropic Skills integration.

---

## 1. Boot Sequence

Before making edits in any session:
1. Read `AGENTS.md` (universal engineering & security contract).
2. Read `.ai/memory/project-standards.md` and `.ai/memory/forbidden-patterns.md`.
3. Detect active stack (`package.json`, `composer.json`, `app.json`, `next.config.*`, `tsconfig.json`) and load only the matching context file from `.ai/contexts/`:
   - MERN: `.ai/contexts/mern.md`
   - Next.js: `.ai/contexts/nextjs.md`
   - React Native: `.ai/contexts/react-native.md`
   - PHP: `.ai/contexts/php.md`
   - 3D / R3F: `.ai/contexts/three-d.md`
   - CRM / ERP / Billing: `.ai/contexts/enterprise-saas.md`
4. Load matching rules from `.ai/rules/` and active skill guides from `.ai/skills/`.

---

## 2. Claude Code Working Style

- **Plan Mode first** for multi-file changes, schema migrations, auth flows, billing logic, or architectural refactors. Present affected files, data flow, risks, and verification commands.
- **Parallel read, sequential risk.** Read independent files and run independent searches in parallel; serialize dependent edits and migrations.
- **Subagents for bounded exploration.** Keep main context crisp; delegate broad repo sweeps or independent review passes.
- **Exact edits.** Prefer surgical edits over full-file rewrites when changing existing production modules.
- **Verify with shell tools.** Run real typecheck, lint, test, and build scripts before declaring completion. Never fake or assume passing output.

---

## 3. Anthropic & Companion Skills Priority

Route tasks to installed skills per `.ai/skills/routing-matrix.md`:
- **Anthropic Skills:** Document generation, structured specs, refactoring workflows, test authoring, PDF/XLSX/DOCX reporting for ERP/billing exports.
- **Emilkowalski Skills:** Interaction design, spring/easing motion polish, crisp transitions, micro-interactions, layout animations, accessible drawers/dialogs/toasts.
- **CaldoAI Skills:** System architecture decomposition, multi-step AI workflow orchestration, rigorous review gates.
- **UI UX Pro Max Skills:** Visual hierarchy, design token architecture, high-conversion landing pages, enterprise SaaS/CRM/ERP dashboards, responsive systems.

---

## 4. Mandatory Checkpoints by Task Type

| Task | Required Reads | Required Verification |
|---|---|---|
| API endpoint | `.ai/backend/api-design.md`, `.ai/security/owasp-api-top10.md` | Schema validation, authz test, integration test |
| DB migration | `.ai/database/migrations.md`, `checklists/database-migration.md` | Up/down test, index review, expand-contract check |
| Auth / Tenant / RBAC | `.ai/security/authentication.md`, `.ai/security/multi-tenant-isolation.md` | Cross-tenant negative test, role matrix test |
| Billing / Invoice / Tax | `.ai/domains/billing.md`, `checklists/billing-pci-tax.md` | Integer/decimal precision, idempotency, ledger balance test |
| UI / Design System | `.ai/ui-ux/README.md`, `.ai/frontend/accessibility.md` | Keyboard nav, contrast, 4 UI states, responsive check |
| 3D / R3F Scene | `.ai/three-d/r3f-architecture.md`, `checklists/threejs-performance.md` | Disposal check, DPR cap, fallback UI, perf budget |
| React Native Screen | `.ai/react-native/expo.md` or `cli.md`, `.ai/rules/react-native.md` | Safe area, offline state, secure storage, list perf |
| PHP Module | `.ai/php/README.md`, `.ai/rules/php.md` | `strict_types=1`, PHPStan/Psalm level, PHPUnit/Pest |
| PR Review | `.ai/reviews/pr-review.md`, `.ai/reviews/security-review.md` | Severity-ranked findings (Blocker / Major / Minor / Nit) |

---

## 5. Output Discipline

- Lead with the direct outcome or decision; keep explanations sharp and senior-level.
- Cite exact file paths and line numbers for findings and edits.
- Explicitly list what was verified, what was NOT verified, and any residual risks.
- Never silently commit, force-push, drop databases, or modify production secrets.
