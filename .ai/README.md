# `.ai/` — Enterprise Developer OS Engineering Brain

> **Authority:** Canonical index for all AI instructions, rules, memory, skills, contexts, and stack blueprints inside `developer-os`.  
> **Root Contract:** Always load [AGENTS.md](../AGENTS.md) first; resolve conflicts using the precedence hierarchy defined there.

---

## Loading Strategy (Preserve Context Quality)

Do **not** load the entire `.ai/` directory into a single prompt. Load the smallest sufficient slice:

1. **Always:** `../AGENTS.md` + `.ai/memory/project-standards.md` + `.ai/memory/forbidden-patterns.md`
2. **Task Stack:** One context loader from `.ai/contexts/` (e.g., `nextjs.md`, `mern.md`, `php.md`, `react-native.md`, `three-d.md`, `enterprise-saas.md`)
3. **Hard Constraints:** Relevant rule files from `.ai/rules/` (always include `security.md` for production code)
4. **Domain / Layer Deep Dive:** Specific guides from `.ai/architecture/`, `.ai/backend/`, `.ai/frontend/`, `.ai/database/`, `.ai/security/`, `.ai/domains/`, `.ai/php/`, `.ai/react-native/`, `.ai/three-d/`
5. **Specialized Capabilities:** Route through `.ai/skills/routing-matrix.md`
6. **Review & Verify:** Corresponding checklist/guide in `.ai/reviews/`, `.ai/testing/`, or `../checklists/`

---

## Complete Directory Index

### Core Governance & Context (Owned Index)

| Directory | Purpose | Key Files |
|---|---|---|
| [rules/](./rules/) | Non-negotiable enforceable engineering rules per language/layer | `coding.md`, `typescript.md`, `javascript.md`, `clean-code.md`, `error-handling.md`, `naming.md`, `security.md`, `react.md`, `nextjs.md`, `tailwind.md`, `nodejs.md`, `express.md`, `api.md`, `database.md`, `react-native.md`, `php.md`, `performance.md`, `three-d.md`, `testing.md`, `git.md` |
| [memory/](./memory/) | Durable cross-session standards, ADRs, defaults, banned patterns, glossary | `project-standards.md`, `architecture-decisions.md`, `stack-defaults.md`, `forbidden-patterns.md`, `security-baseline.md`, `domain-glossary.md`, `session-handoff.md`, `conventions.md` |
| [skills/](./skills/) | External & custom AI skill ecosystems and routing contract | `README.md`, `routing-matrix.md`, `anthropic-skills.md`, `emilkowalski-skills.md`, `caldoai-skills.md`, `ui-ux-pro-max-skills.md`, `custom-skill-spec.md`, `skill-verification.md` |
| [contexts/](./contexts/) | Compact, high-signal per-stack AI context loaders | `mern.md`, `nextjs.md`, `react-native.md`, `php.md`, `three-d.md`, `enterprise-saas.md` |
| [stack/](./stack/) | End-to-end production architecture & tooling blueprints | `mern.md`, `nextjs.md`, `php.md`, `postgresql.md`, `mysql.md`, `mongodb.md`, `react-native.md`, `sql.md`, `three-d.md` |

### Engineering Domains & Specializations

| Directory | Scope |
|---|---|
| [agents/](./agents/) | Specialized agent personas (`backend.md`, `frontend.md`, `reviewer.md`, etc.) |
| [architecture/](./architecture/) | Clean Architecture, SOLID, DDD, CQRS, design patterns |
| [backend/](./backend/) | Node.js, Express, PHP, API design, auth, queues, caching, payments, logging, storage |
| [database/](./database/) | PostgreSQL, MySQL, MongoDB, Redis, schema design, indexing, migrations, transactions, auditing |
| [devops/](./devops/) | CI/CD, Docker, observability, SRE, Linux/Nginx hardening, rollback runbooks |
| [domains/](./domains/) | CRM, ERP, billing/invoicing/ledger, business websites, landing pages |
| [frontend/](./frontend/) | React, Next.js, TypeScript, Tailwind, design system, state, forms, SEO, accessibility, animations |
| [performance/](./performance/) | Web Vitals, Node/PHP/DB/React Native/3D performance engineering |
| [php/](./php/) | Modern PHP 8.3+, Laravel, PDO, Composer, PHPStan, Pest/PHPUnit |
| [prompts/](./prompts/) | Reusable staff-engineer prompt templates (`create-feature.md`, `fix-bug.md`, `code-review.md`, etc.) |
| [react-native/](./react-native/) | Expo, Bare CLI, navigation, auth, storage, offline sync, store releases |
| [reviews/](./reviews/) | PR, security, architecture, database, performance, UI, mobile, and 3D review guides |
| [security/](./security/) | OWASP Top 10, API Top 10, ASVS L2, auth, JWT, CSRF, XSS, SQLi, secrets, headers, uploads |
| [standards/](./standards/) | Enterprise naming, folder structures, Git conventions, API/DB/testing standards |
| [templates/](./templates/) | AI task, bug report, feature request, and PR checklist templates |
| [testing/](./testing/) | Test pyramid, Vitest/Jest, Playwright, PHPUnit, Maestro, load & security testing |
| [three-d/](./three-d/) | Three.js, React Three Fiber (R3F), drei, shaders, GLTF asset pipelines, WebGL perf |
| [ui-ux/](./ui-ux/) | Design tokens, typography, motion micro-interactions, WCAG 2.2 AA, enterprise UX |
| [workflows/](./workflows/) | End-to-end execution playbooks (`new-feature.md`, `bug-fix.md`, `code-review.md`, etc.) |

---

## Fast Task Routing

| Task | Load These Files |
|---|---|
| New Next.js SaaS feature | `contexts/nextjs.md`, `rules/security.md`, `rules/typescript.md`, `rules/nextjs.md`, `workflows/new-feature.md` |
| Express / Node REST API | `contexts/mern.md`, `rules/security.md`, `rules/nodejs.md`, `rules/express.md`, `rules/api.md` |
| PHP 8.3+ / Laravel module | `contexts/php.md`, `rules/security.md`, `rules/php.md`, `rules/database.md` |
| Multi-tenant CRM/ERP/Billing | `contexts/enterprise-saas.md`, `memory/security-baseline.md`, `memory/domain-glossary.md`, `rules/database.md` |
| Database schema / migration | `stack/postgresql.md` (or `mysql.md`/`mongodb.md`), `rules/database.md`, `database/migrations.md` |
| React Native Expo/CLI screen | `contexts/react-native.md`, `rules/react-native.md`, `rules/security.md` |
| Interactive 3D / R3F scene | `contexts/three-d.md`, `rules/three-d.md`, `rules/performance.md` |
| Motion / UI / landing polish | `skills/emilkowalski-skills.md`, `skills/ui-ux-pro-max-skills.md`, `rules/tailwind.md` |
| PR / security audit | `reviews/pr-review.md`, `rules/security.md`, `memory/forbidden-patterns.md`, `security/owasp-checklist.md` |

---

## Governance & Validation

- Every rule in `.ai/rules/` uses `MUST` / `MUST NOT` / `SHOULD` per RFC 2119 semantics.
- Relaxing any `MUST` security or correctness invariant requires a documented ADR referenced in `.ai/memory/architecture-decisions.md`.
- Validate internal markdown links and JSON configs after edits:
  ```bash
  node ./scripts/validate-repo.mjs
  ```
