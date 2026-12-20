# Folder Structure Standard (Universal)

> **Scope:** Canonical feature-first repository organization principles applying to all stacks in this Developer OS.  
> **Stack-Specific Blueprints:** See `.ai/standards/folder-structures/` (`mern.md`, `nextjs.md`, `react-native-expo.md`, `react-native-cli.md`, `php-laravel.md`, `clean-php.md`, `monorepo-turborepo.md`, `crm.md`, `erp.md`, `billing.md`, `threejs-r3f.md`).

---

## 1. Universal Principle: Feature-First + Layered Inside

Organize top-level code by **business capability / bounded context**, NOT by technical file type. Inside each feature module, separate Clean Architecture rings (`domain`, `application`, `infrastructure`, `presentation`).

```text
# CORRECT: Feature-first (scales to 100+ modules)
src/
├── bootstrap/                  # Composition root, server startup, DI, telemetry
├── config/                     # Schema-validated env/runtime configuration
├── shared/                     # Pure Shared Kernel ONLY (Money, TenantId, errors, Result)
├── modules/
│   ├── identity/
│   │   ├── index.ts            # Public API surface ONLY
│   │   ├── domain/
│   │   ├── application/
│   │   ├── infrastructure/
│   │   └── presentation/
│   ├── billing/
│   └── crm/
└── tests/                      # Cross-module integration, contract, and E2E suites

# FORBIDDEN: Giant horizontal type buckets
src/
├── controllers/                # 90 unrelated files
├── services/                   # 110 unrelated files
├── models/                     # 80 unrelated files
└── utils/                      # 2,000-line dumping ground
```

---

## 2. Canonical Directory Responsibilities

| Directory | Allowed Contents | Forbidden Contents |
|---|---|---|
| `bootstrap/` | App entrypoint, DI wiring, middleware registration, graceful shutdown, OpenTelemetry init | Domain business rules, route-level SQL |
| `config/` | Typed config loaders validated via Zod / DataObject at boot | Hard-coded secrets, mutable runtime state |
| `shared/` | Stable cross-cutting primitives (`TenantId`, `Money`, `ClockPort`, `DomainError`, logger interface) | Feature-specific DTOs, `miscUtils.ts`, ORM models |
| `modules/<name>/` | Single bounded context with public facade `index.ts` | Deep imports into sibling module internals |
| `modules/<name>/domain/` | Entities, Aggregates, Value Objects, Domain Events, Domain Errors, pure policies | DB drivers, HTTP types, `process.env`, loggers |
| `modules/<name>/application/` | Use cases, Commands/Queries, Ports, DTOs, authz policies | Vendor SDKs, SQL builders, framework controllers |
| `modules/<name>/infrastructure/` | Repository impls, mappers, queue/email/payment adapters, migrations (or top-level `db/`) | Business branching rules |
| `modules/<name>/presentation/` | Controllers, route definitions, request/response schemas, presenters, UI components | Direct DB queries, inline SQL |
| `tests/` | Integration, API contract, multi-tenant isolation, and E2E tests | Production code helpers exported to `src/` |

---

## 3. Barrel File & Export Hygiene Rules

1. **Module root barrel (`modules/<name>/index.ts`) is mandatory** as the sole public import boundary for sibling modules.
2. **Avoid internal barrel spam (`index.ts` in every subfolder):** Deep re-export barrels break tree-shaking, create circular import traps, and slow TS/bundler resolution. Import directly by concrete filename **within** the same module.
3. **Colocate unit tests** next to the code they test (`invoice.entity.test.ts` alongside `invoice.entity.ts`) **or** mirror exact path under `tests/unit/` — pick one convention per repo and enforce it uniformly.

---

## 4. Verification Checklist

- [ ] Every top-level module maps to a real business capability, not a technical layer.
- [ ] Maximum directory depth inside `src/modules/<name>/` stays concise (<= 4 levels where practical).
- [ ] Every module exposes a single public facade (`index.ts` / `Contract` class); deep cross-module imports fail CI.
- [ ] Zero generic `utils/`, `helpers/`, or `common/` dumping grounds exceed cohesive single-purpose modules.
- [ ] Generated artifacts (`dist/`, `build/`, `.next/`, `coverage/`, `vendor/`, `node_modules/`) are gitignored.
