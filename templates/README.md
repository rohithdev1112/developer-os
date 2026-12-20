# Bootstrap Templates Catalog

Production-ready, security-first, zero-demo templates for bootstrapping applications, modules, database schemas, mobile screens, PHP APIs, 3D scenes, and security artifacts.

> **Standards Baseline:** Every template enforces [AGENTS.md](../AGENTS.md), strict typing (`tsconfig.base.json` / PHP 8.3 `strict_types=1`), OWASP Top 10 & API Top 10 controls, tenant isolation, and RFC 9457 Problem Details error contracts.

---

## Directory Index

### VS Code Workspace (`templates/.vscode/`)
| Template | Purpose |
|---|---|
| [settings.json](./.vscode/settings.json) | Hardened editor defaults: format-on-save, strict TS/PHP/Biome, secret-file guards, excluded noise |
| [extensions.json](./.vscode/extensions.json) | Curated extension recommendations across TS/Next.js, PHP, DB, Docker, security, and testing |
| [tasks.json](./.vscode/tasks.json) | Ready-to-run build, lint, typecheck, test, validation, and secret-scan tasks |

### Backend — Node.js / Express / TypeScript (`templates/backend/`)
| Template | Purpose |
|---|---|
| [api-template.md](./backend/api-template.md) | REST API endpoint design spec (OpenAPI 3.1, authz, idempotency, RFC 9457, rate limits) |
| [service-template.md](./backend/service-template.md) | Domain service contract blueprint (use-case flow, invariants, transaction boundaries, errors) |
| [controller-template.ts](./backend/controller-template.ts) | Strict Express controller with Zod validation, tenant-scoped authz, cursor pagination, RFC 9457 errors |
| [repository-template.ts](./backend/repository-template.ts) | Parameterized PostgreSQL repository interface & implementation with tenant isolation and optimistic locking |
| [error-handler-template.ts](./backend/error-handler-template.ts) | Typed `AppError` hierarchy + Express global RFC 9457 Problem Details middleware with secret redaction |
| [env-schema-template.ts](./backend/env-schema-template.ts) | Fail-fast Zod environment variable validation schema (zero defaults for secrets) |
| [express-app-template.ts](./backend/express-app-template.ts) | Hardened Express application factory (Helmet, CORS allowlist, request ID, rate limiting, shutdown) |

### Frontend — React / Next.js App Router (`templates/frontend/`)
| Template | Purpose |
|---|---|
| [feature-template.md](./frontend/feature-template.md) | Vertical feature slice spec (routes, state machine, a11y, security, tests) |
| [page-template.md](./frontend/page-template.md) | Next.js App Router page spec (RSC/Client split, SEO metadata, Web Vitals, 4 UI states) |
| [next-layout-template.tsx](./frontend/next-layout-template.tsx) | Production root layout (metadata, nonce CSP integration, font optimization, skip link, error boundary) |
| [api-client-template.ts](./frontend/api-client-template.ts) | Typed `fetch` API client with timeout, retry with backoff, idempotency keys, RFC 9457 parsing |
| [form-template.tsx](./frontend/form-template.tsx) | Accessible React form with Zod validation, field-level errors, server error mapping, submit lock |
| [data-table-template.tsx](./frontend/data-table-template.tsx) | Generic typed data table with sorting, cursor pagination, loading/empty/error states, WCAG semantics |

### Database — PostgreSQL / MySQL / Ledger (`templates/database/`)
| Template | Purpose |
|---|---|
| [schema-template.md](./database/schema-template.md) | Relational/document schema design spec (constraints, indexes, tenancy, retention, rollback) |
| [migration-postgres-template.sql](./database/migration-postgres-template.sql) | Idempotent PostgreSQL 16+ expand-contract migration with constraints, triggers, and partial indexes |
| [migration-mysql-template.sql](./database/migration-mysql-template.sql) | Safe MySQL 8.x InnoDB (`utf8mb4_0900_ai_ci`) tenant-scoped migration with FK and composite indexes |
| [rls-policy-template.sql](./database/rls-policy-template.sql) | Fail-closed PostgreSQL Row-Level Security (`FORCE ROW LEVEL SECURITY`) tenant isolation template |
| [double-entry-ledger-template.sql](./database/double-entry-ledger-template.sql) | Immutable double-entry accounting ledger (minor units `BIGINT`, balanced journal enforcement) |

### React Native — Expo & CLI (`templates/react-native/`)
| Template | Purpose |
|---|---|
| [screen-template.md](./react-native/screen-template.md) | Mobile screen spec (safe areas, offline/retry, keyboard avoidance, a11y, analytics) |
| [api-client-template.ts](./react-native/api-client-template.ts) | React Native API client with single-flight token refresh, AbortController timeout, offline guard |
| [secure-storage-template.ts](./react-native/secure-storage-template.ts) | Typed Keychain/Keystore storage wrapper over `expo-secure-store` (zero `AsyncStorage` secrets) |
| [app-json-template.json](./react-native/app-json-template.json) | Hardened Expo `app.json` template (strict deep linking, ATS/HTTPS, Hermes, permissions) |

### PHP 8.3+ — Clean Modern PHP (`templates/php/`)
| Template | Purpose |
|---|---|
| [controller-template.php](./php/controller-template.php) | Strict PHP 8.3 controller with PSR-7/HTTP-style contract, input validation, RFC 9457 JSON response |
| [service-template.php](./php/service-template.php) | Domain service with constructor promotion, transaction closure, tenant-scoped authorization |
| [repository-template.php](./php/repository-template.php) | Hardened PDO repository (`EMULATE_PREPARES => false`, bound params, tenant scoping) |
| [dto-template.php](./php/dto-template.php) | Immutable PHP 8.3 `final readonly` request/response/filter DTOs with explicit validation |
| [composer-template.json](./php/composer-template.json) | Production `composer.json` with PHP 8.3 constraint, PSR-4 autoload, PHPStan, Pest, CS Fixer |
| [phpstan-template.neon](./php/phpstan-template.neon) | Strict PHPStan level 9 / bleeding-edge static analysis configuration |

### 3D / Three.js / React Three Fiber (`templates/three-d/`)
| Template | Purpose |
|---|---|
| [scene-canvas-template.tsx](./three-d/scene-canvas-template.tsx) | Production R3F `<Canvas>` with DPR cap, error boundary, WebGL context-loss fallback, disposal |
| [r3f-performance-config.md](./three-d/r3f-performance-config.md) | Frame budget, draw-call/triangle caps, instancing, LOD, shadow & lighting configuration |
| [asset-pipeline.md](./three-d/asset-pipeline.md) | GLTF/GLB compression (Draco/Meshopt/KTX2), validation, naming, and CI budget enforcement |

### Security Artifacts (`templates/security/`)
| Template | Purpose |
|---|---|
| [security-review-template.md](./security/security-review-template.md) | Structured security review report (`BLOCKER`–`NIT`, OWASP Top 10/API Top 10, ASVS L2) |
| [threat-model-template.md](./security/threat-model-template.md) | STRIDE threat model blueprint (trust boundaries, DFD, abuse cases, mitigations, residual risk) |
| [csp-headers-template.md](./security/csp-headers-template.md) | Nonce-based CSP Level 3 and hardened HTTP security headers (Nginx, Express, Next.js) |

### Full Project Blueprints (`templates/projects/`)
| Template | Purpose |
|---|---|
| [mern-stack.md](./projects/mern-stack.md) | End-to-end MongoDB + Express + React + Node.js TypeScript production blueprint |
| [nextjs-saas.md](./projects/nextjs-saas.md) | Multi-tenant Next.js App Router SaaS blueprint (auth, billing, RLS, observability) |
| [react-native-expo.md](./projects/react-native-expo.md) | Production Expo React Native mobile app blueprint (EAS, offline sync, store release) |
| [php-api.md](./projects/php-api.md) | Clean PHP 8.3+ REST API blueprint (Docker, Nginx, PHP-FPM, PostgreSQL/MySQL, CI) |
| [crm-blueprint.md](./projects/crm-blueprint.md) | Multi-tenant CRM domain blueprint (leads, pipelines, accounts, activities, audit log) |
| [erp-blueprint.md](./projects/erp-blueprint.md) | Modular ERP blueprint (inventory, procurement, orders, approvals, stock ledger) |
| [billing-blueprint.md](./projects/billing-blueprint.md) | Billing & invoicing blueprint (subscriptions, taxes, webhooks, idempotency, double-entry) |
| [landing-page-blueprint.md](./projects/landing-page-blueprint.md) | High-conversion business website & landing page blueprint (SEO, Core Web Vitals, motion, a11y) |

---

## Usage Rules

1. **Copy, do not edit in place.** Keep `templates/` clean and reusable.
2. **Replace every `<PLACEHOLDER>`** (namespaces, table names, route prefixes, bundle IDs, origins) before committing.
3. **Never commit secrets.** Wire credentials exclusively via environment validation schemas or a secret manager.
4. **Preserve security gates.** Do not remove tenant scoping, validation, `EMULATE_PREPARES => false`, `FORCE ROW LEVEL SECURITY`, or RFC 9457 error sanitization when adapting templates.
5. **Run project checks after copying:** `typecheck`, `lint`, `test`, `build`, and secret scan.
