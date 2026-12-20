# Enterprise Developer OS

Production-grade, security-first, AI-native **Developer Operating System** for daily senior/principal full-stack engineering.

Not a demo repo. Not a tutorial collection. This is a permanent, reusable engineering baseline enforcing **Clean Architecture, SOLID, OWASP ASVS/Top 10, deterministic AI workflows, and strict production standards** across every project.

---

## Supported Stack & Domains

| Category | Technologies & Domains |
|---|---|
| **Web Full Stack** | MERN (MongoDB, Express, React, Node.js), Next.js (App Router), TypeScript |
| **Mobile** | React Native (Expo & Bare CLI) |
| **PHP Ecosystem** | PHP 8.3+, Laravel, Modern Clean PHP (PSR-12 / PER-CS 2.0) |
| **Databases** | PostgreSQL 16/17, MySQL 8.x, MongoDB 7+, Redis |
| **APIs** | REST (OpenAPI 3.1, RFC 9457), Webhooks, Idempotency, Rate Limiting |
| **3D / Interactive** | Three.js, React Three Fiber (R3F), drei, GLTF pipelines, WebGL perf |
| **Business Domains** | CRM, ERP, Billing / Invoicing / Ledger Software, Business Websites, High-Conversion Landing Pages |
| **AI & DX Tooling** | VS Code, GitHub, Gemini Premium, Claude Code, Copilot, MCP, Anthropic Skills, Emilkowalski Skills, CaldoAI Skills, UI UX Pro Max Skills |

---

## Repository Architecture

```text
developer-os/
├── AGENTS.md                        # Universal AI contract (single source of truth)
├── CLAUDE.md                        # Claude Code adapter
├── GEMINI.md                        # Gemini / Antigravity adapter
├── COPILOT.md                       # GitHub Copilot adapter
├── developer-os.code-workspace      # Multi-root VS Code workspace template
├── .ai/                             # Complete AI engineering brain
│   ├── agents/                      # Specialized agent personas (backend, frontend, security, etc.)
│   ├── architecture/                # Clean Architecture, SOLID, DDD, CQRS, design patterns
│   ├── backend/                     # Node, Express, PHP, APIs, auth, queues, caching, payments
│   ├── contexts/                    # Compact per-stack AI context loaders
│   ├── database/                    # PostgreSQL, MySQL, MongoDB, Redis, indexing, migrations, RLS
│   ├── devops/                      # CI/CD, observability, SRE, Linux/Nginx hardening, rollbacks
│   ├── domains/                     # CRM, ERP, Billing/Ledger, Business Sites, Landing Pages
│   ├── frontend/                    # React, Next.js, TypeScript, Tailwind, state, forms, SEO
│   ├── memory/                      # Durable AI memory, standards, ADRs, forbidden patterns
│   ├── performance/                 # Web Vitals, Node/PHP/DB/RN/3D performance engineering
│   ├── php/                         # PHP 8.3+, Laravel, PDO, Composer, PHPStan, PHPUnit/Pest
│   ├── prompts/                     # Reusable senior-engineer prompt library
│   ├── react-native/                # Expo, CLI, navigation, storage, offline, store releases
│   ├── reviews/                     # PR, security, architecture, DB, UI, mobile, 3D reviews
│   ├── rules/                       # Hard enforceable rules per language/domain
│   ├── security/                    # OWASP Top 10, API Top 10, ASVS, Auth, JWT, PCI, tenant isolation
│   ├── skills/                      # Anthropic, Emilkowalski, CaldoAI, UI UX Pro Max integration
│   ├── stack/                       # End-to-end stack blueprints
│   ├── standards/                   # Enterprise naming, folder structures, Git, API, DB, testing
│   ├── templates/                   # AI task & review templates
│   ├── testing/                     # Pyramid, Vitest/Jest, Playwright, PHPUnit, Maestro, load/sec
│   ├── three-d/                     # Three.js, R3F, shaders, asset pipeline, WebGL performance
│   ├── ui-ux/                       # Tokens, typography, motion, WCAG 2.2 AA, CRM/ERP/billing UX
│   └── workflows/                   # End-to-end engineering playbooks
├── .github/                         # Workflows, CODEOWNERS, Dependabot, PR/Issue templates
├── .vscode/                         # Production VS Code settings, tasks, launch, snippets, MCP
├── architecture/                    # C4, system design, domain architectures & ADR templates
├── checklists/                      # Copy-paste execution checklists (security, release, PCI, etc.)
├── docker/                          # Hardened multi-stage Dockerfiles & Compose blueprints
├── docs/                            # Engineering guides & reusable documentation templates
├── mcp/                             # MCP server configurations, catalog, security policy & templates
├── scripts/                         # PowerShell, Bash & Node automation scripts
├── templates/                       # Bootstrap templates for apps, modules, infra & configs
└── tools/                           # Tooling catalog & static analysis configs
```

---

## Quick Start

### 1. Validate Repository Integrity
```powershell
pwsh -File ./scripts/validate-repo.ps1
```
or with Node.js:
```bash
node ./scripts/validate-repo.mjs
```

### 2. Configure VS Code Profile
```powershell
pwsh -File ./scripts/setup-vscode.ps1
```

### 3. Bootstrap a New Project from Developer OS
```powershell
# PowerShell
pwsh -File ./scripts/new-project.ps1 -Stack nextjs -TargetPath ../my-saas-app -Name my-saas-app

# Bash
./scripts/new-project.sh --stack mern-api --target ../my-api --name my-api
```

### 4. Sync AI Contracts into an Existing Project
```powershell
pwsh -File ./scripts/sync-ai-config.ps1 -TargetPath ../existing-repo -Stack nextjs
```

---

## Core Standards Index

- **Universal AI Contract:** [AGENTS.md](./AGENTS.md)
- **Security Policy & OWASP Baseline:** [SECURITY.md](./SECURITY.md) | [.ai/security/README.md](./.ai/security/README.md)
- **Branch Strategy:** [docs/branch-strategy.md](./docs/branch-strategy.md)
- **Release Workflow:** [docs/release-workflow.md](./docs/release-workflow.md)
- **Development Standards:** [docs/development-standards.md](./docs/development-standards.md)
- **Deployment Standards:** [docs/deployment-standards.md](./docs/deployment-standards.md)
- **Checklists:** [checklists/README.md](./checklists/README.md)
- **Prompt Library:** [.ai/prompts/README.md](./.ai/prompts/README.md)
- **AI Skills Integration:** [.ai/skills/README.md](./.ai/skills/README.md)
- **MCP Integration:** [mcp/README.md](./mcp/README.md)

---

## Contributing & Governance

See [CONTRIBUTING.md](./CONTRIBUTING.md), [CHANGELOG.md](./CHANGELOG.md), and [CODE_OF_CONDUCT.md](./CODE_OF_CONDUCT.md). Every rule change that weakens a security or correctness gate requires an approved ADR under `architecture/adr/`.

# AI IDE Compatibility

Developer OS is designed to be AI-tool independent.

The same engineering standards, prompts, templates, workflows, and quality gates should work across different AI coding assistants.

---

## Supported AI IDEs

| IDE / Tool | Status | Notes |
|------------|--------|-------|
| VS Code + GitHub Copilot | ✅ Supported | Primary development environment |
| Gemini | ✅ Supported | Architecture, planning and implementation |
| Claude Code | ✅ Supported | Deep engineering and code review |
| Cursor | ✅ Supported | Reads project rules and AI instructions |
| Windsurf | ✅ Supported | Uses repository rules and workflows |
| Roo Code | ✅ Supported | Uses Developer OS standards |
| Cline | ✅ Supported | Uses Developer OS standards |
| OpenAI Codex CLI | ✅ Supported | Engineering tasks and automation |
| OpenCode | ✅ Supported | Uses Developer OS as the project knowledge base |
| Aider | ✅ Supported | Terminal-based AI development |
| Continue.dev | ✅ Supported | Local AI workflows |

---

# Developer OS Workflow

```
Client Requirement
        ↓
Developer OS
        ↓
Architecture
        ↓
AI Agent
        ↓
Implementation
        ↓
Review
        ↓
Security
        ↓
Testing
        ↓
Deployment
```

---

# Repository Priority

Every AI assistant should follow this order:

1. AGENTS.md
2. Engineering Standards
3. Stack Standards
4. Project Templates
5. AI Rules
6. AI Workflows
7. AI Memory
8. Quality Gates
9. Enterprise Personas
10. Project Instructions

If two instructions conflict, the higher priority item wins.

---

# Engineering Principles

- Production-ready code only
- Security by default
- Maintainable architecture
- Reusable components
- Clean code
- SOLID principles
- OWASP practices
- Performance first
- Accessibility aware
- Documentation required
- Testable implementation
- No unnecessary complexity
- No duplicate logic
- No placeholder implementations

---

# AI Behavior

Every AI assistant should:

- Understand the project before coding.
- Follow the existing architecture.
- Reuse existing components whenever possible.
- Keep changes minimal and focused.
- Preserve code consistency.
- Respect project standards.
- Avoid breaking existing functionality.
- Generate production-quality code.
- Perform a self-review before completing work.

---

# Mission

Developer OS is the single source of engineering standards for every project.

All AI tools must adapt to Developer OS.

Developer OS must never be rewritten to fit a specific AI tool.
