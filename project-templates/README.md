# Project Templates — Module 5 Index

> **Authority:** Reusable, zero-source-code starter packs built on [AGENTS.md](../AGENTS.md), Module 3 ([.ai/standards/README.md](../.ai/standards/README.md)), and Module 4 ([stack-standards/README.md](../stack-standards/README.md)).  
> **Contents per Pack:** `README.md`, `blueprint.md`, `checklists.md`, `template.manifest.json`, `.env.example` — covering all 16 required project starter artifacts without generating application source code.

---

## Core Stack Starters

| Template | Pack | Primary Stack Standards |
|---|---|---|
| MERN | [./mern/](./mern/README.md) | [react](../stack-standards/frontend/react.md), [nodejs](../stack-standards/backend/nodejs.md), [express](../stack-standards/backend/express.md) |
| Next.js | [./nextjs/](./nextjs/README.md) | [nextjs](../stack-standards/frontend/nextjs.md), [react](../stack-standards/frontend/react.md), [typescript](../stack-standards/frontend/typescript.md), [tailwind](../stack-standards/frontend/tailwind.md) |
| Express API | [./express-api/](./express-api/README.md) | [nodejs](../stack-standards/backend/nodejs.md), [express](../stack-standards/backend/express.md), [postgresql](../stack-standards/database/postgresql.md) |
| PHP | [./php/](./php/README.md) | [php](../stack-standards/backend/php.md), [mysql](../stack-standards/database/mysql.md), [postgresql](../stack-standards/database/postgresql.md) |
| React Native (Expo) | [./react-native-expo/](./react-native-expo/README.md) | [react-native](../stack-standards/mobile/react-native.md), [expo](../stack-standards/mobile/expo.md) |
| React Native CLI | [./react-native-cli/](./react-native-cli/README.md) | [react-native](../stack-standards/mobile/react-native.md), [react-native-cli](../stack-standards/mobile/react-native-cli.md) |

## Business & Enterprise Domain Starters

| Template | Pack | Primary Domain Standards |
|---|---|---|
| ERP | [./erp/](./erp/README.md) | [erp](../stack-standards/domains/erp.md), [postgresql](../stack-standards/database/postgresql.md) |
| CRM | [./crm/](./crm/README.md) | [crm](../stack-standards/domains/crm.md), [postgresql](../stack-standards/database/postgresql.md) |
| Billing Software | [./billing-software/](./billing-software/README.md) | [billing](../stack-standards/domains/billing.md), [postgresql](../stack-standards/database/postgresql.md) |
| Business Portfolio | [./business-portfolio/](./business-portfolio/README.md) | [business-portfolio](../stack-standards/domains/business-portfolio.md), [nextjs](../stack-standards/frontend/nextjs.md) |
| Landing Page | [./landing-page/](./landing-page/README.md) | [landing-pages](../stack-standards/domains/landing-pages.md), [nextjs](../stack-standards/frontend/nextjs.md) |
| SaaS | [./saas/](./saas/README.md) | [saas](../stack-standards/domains/saas.md), [nextjs](../stack-standards/frontend/nextjs.md), [postgresql](../stack-standards/database/postgresql.md) |
| Admin CRM | [./admin-crm/](./admin-crm/README.md) | [admin-crm](../stack-standards/domains/admin-crm.md), [crm](../stack-standards/domains/crm.md) |

---

## Usage

1. Copy the desired `project-templates/<slug>/` files into the target repository's `docs/project-template/` (or root for `README.md` and `.env.example`).
2. Populate `<PLACEHOLDER>` values in `.env.example` (never commit real `.env`).
3. Sync root AI contracts via `scripts/sync-ai-config.ps1` / `scripts/sync-ai-config.sh` and register external skills via `.ai/skills/registry.json` (do not copy external skill repos).
4. Execute every step in `blueprint.md` → **Project Initialization Workflow** and sign off `checklists.md` before launch.
