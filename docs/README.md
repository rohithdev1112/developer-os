# Engineering Documentation & Playbooks

Canonical developer handbooks, stack guides, operational standards, and reusable engineering document templates for **Enterprise Developer OS**.

Every guide is written for senior/staff execution: concrete architectural rules, exact configuration defaults, failure-mode prevention, and direct cross-links into `.ai/` specifications, `architecture/` blueprints, and `checklists/`.

---

## Stack & Domain Engineering Guides

| Guide | Scope |
|---|---|
| [Backend Guide](./backend-guide.md) | Node.js 22 / Express / TypeScript API design, validation, layered structure, auth, errors |
| [Backend Advanced](./backend-advanced.md) | Concurrency, idempotency, transactional outbox, queues, resilience, distributed tracing, multi-tenancy |
| [Database Guide](./database-guide.md) | PostgreSQL 16/17, MySQL 8.x, MongoDB 7+, Redis, indexing, RLS, expand-contract migrations, backups |
| [Frontend Guide](./frontend-guide.md) | React 19 / Next.js App Router, strict TS, RSC boundaries, caching, forms, Core Web Vitals |
| [UI Engineering](./ui-engineering.md) | Design tokens, component anatomy, 4-state discipline, data grids, motion, WCAG 2.2 AA |
| [React Native Guide](./react-native-guide.md) | Expo & Bare CLI, navigation, SecureStore, FlashList, offline sync, store release pipeline |
| [PHP Guide](./php-guide.md) | PHP 8.3+ / Laravel, strict types, PER-CS 2.0, PDO security, PHPStan/Pest, PHP-FPM hardening |
| [3D Web Guide](./three-d-guide.md) | Three.js / React Three Fiber, GLTF/KTX2 pipeline, disposal, DPR/draw-call budgets, fallbacks |

---

## Security, Standards & Delivery Guides

| Guide | Scope |
|---|---|
| [Security Baseline](./security-baseline.md) | OWASP Top 10 / API Top 10 / ASVS L2 enforcement, auth, crypto, headers, secrets, supply chain |
| [Development Standards](./development-standards.md) | Repo tooling (`eslint`, `biome`, `prettier`, `tsconfig.base.json`, `lefthook`), naming, code quality |
| [Branch Strategy](./branch-strategy.md) | Trunk-based / short-lived branch workflow, branch protection, Conventional Commits, hotfixes |
| [Release Workflow](./release-workflow.md) | SemVer, changelog generation, staged rollouts, canary verification, feature flags, rollback |
| [Deployment Standards](./deployment-standards.md) | Hardened Docker containers, Nginx, zero-downtime deploys, migrations, observability, SLOs |
| [Testing Guide](./testing-guide.md) | Test pyramid, Vitest/Pest/Playwright/Maestro, Testcontainers, contract & negative security tests |
| [VS Code Setup](./vscode.md) | Workspace settings, profiles, tasks, Xdebug/Node/Hermes debugging, snippets, MCP prompts |
| [AI Workflow Guide](./ai-workflow-guide.md) | Using `AGENTS.md`, vendor adapters, `.ai/` context routing, Skills, MCP security policy |

---

## Reusable Documentation Templates

Browse [docs/templates/README.md](./templates/README.md) for copy-paste specs:
[ADR](./templates/adr.md) · [RFC](./templates/rfc.md) · [PRD](./templates/prd.md) · [TDD](./templates/tdd.md) · [API Spec](./templates/api-spec.md) · [Runbook](./templates/runbook.md) · [Postmortem](./templates/postmortem.md) · [Onboarding](./templates/onboarding.md) · [Migration Plan](./templates/migration-plan.md) · [Release Notes](./templates/release-notes.md) · [Security Assessment](./templates/security-assessment.md)

---

## Related Pillars

- [Architecture Blueprints & ADRs](../architecture/README.md)
- [Execution Checklists](../checklists/README.md)
- [AI Agent Contract](../AGENTS.md)
- [Security Policy](../SECURITY.md)
