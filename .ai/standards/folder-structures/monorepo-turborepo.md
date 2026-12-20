# Folder Structure Blueprint: Monorepo (pnpm Workspaces + Turborepo)

> **Scope:** Multi-app TypeScript monorepo (Web, API, Admin, Mobile, Workers) sharing design system, validation contracts, configs, and observability primitives with deterministic caching and strict package boundaries.

---

## 1. Canonical Directory Tree

```text
company-platform/
├── apps/
│   ├── web/                                  # Next.js customer workspace (@repo/web)
│   ├── admin/                                # Internal ops/back-office portal (@repo/admin)
│   ├── api/                                  # Node/Express/Fastify modular monolith (@repo/api)
│   ├── worker/                               # Async queue/outbox processor (@repo/worker)
│   ├── mobile/                               # Optional Expo/RN client (@repo/mobile)
│   └── docs/                                 # Optional Mintlify/Nextra/Docusaurus docs
├── packages/
│   ├── contracts/                            # Pure Zod schemas, API DTOs, event payloads (@repo/contracts)
│   ├── domain-kernel/                        # Pure Money, TenantId, errors, Result (@repo/domain-kernel)
│   ├── ui/                                   # Accessible React design system (@repo/ui)
│   ├── db/                                   # Drizzle/Prisma schema, migrations, RLS helpers (@repo/db)
│   ├── auth/                                 # Shared session/RBAC verification (@repo/auth)
│   ├── observability/                        # Logger (Pino+redact), OTel setup (@repo/observability)
│   ├── eslint-config/                        # Shared flat ESLint + boundary rules (@repo/eslint-config)
│   └── typescript-config/                    # Shared strict base/next/node/rn tsconfigs
├── infra/
│   ├── docker/                               # Local compose (Postgres, Redis, Mailpit, MinIO)
│   └── terraform/                            # IaC modules (separated by env)
├── .github/
│   └── workflows/ci.yml                      # Affected-only lint/typecheck/test/build via Turbo
├── turbo.json                                # Task DAG, outputs, env hashing, remote cache rules
├── pnpm-workspace.yaml                       # Workspace globs + catalog versions
├── package.json                              # Root scripts ONLY (no app runtime deps!)
└── pnpm-lock.yaml                            # Single unified lockfile
```

---

## 2. Dependency Graph & Package Hygiene Rules

```text
apps/web      ---> @repo/ui, @repo/contracts, @repo/domain-kernel
apps/api      ---> @repo/db, @repo/auth, @repo/contracts, @repo/domain-kernel, @repo/observability
apps/worker   ---> @repo/db, @repo/contracts, @repo/domain-kernel, @repo/observability
apps/mobile   ---> @repo/contracts, @repo/domain-kernel   (NO @repo/db or Node-only packages!)
```

- **Strict rule:** `packages/*` must **never** import from `apps/*`.
- **No secret leakage into client apps:** Client apps (`web`, `mobile`) must **never** depend on `@repo/db` or server-only secrets packages.
- **Catalog version alignment:** Use `pnpm` `catalog:` in `pnpm-workspace.yaml` to pin shared versions (`typescript`, `zod`, `react`, `vitest`, `eslint`) across all workspaces and avoid duplicate dependency drift.
- **Explicit `turbo.json` `env` declarations:** Include every runtime/build env var affecting task output in `env` / `globalEnv` so Turborepo never serves stale cache hits across staging/prod builds.
- **Never commit `root` node_modules or per-package duplicate lockfiles.**

---

## 3. Canonical `turbo.json` Skeleton

```json
{
  "$schema": "https://turbo.build/schema.json",
  "globalDependencies": ["tsconfig.json", "pnpm-lock.yaml"],
  "tasks": {
    "build": { "dependsOn": ["^build"], "outputs": ["dist/**", ".next/**", "!.next/cache/**"] },
    "typecheck": { "dependsOn": ["^build"] },
    "lint": { "dependsOn": ["^build"] },
    "test": { "dependsOn": ["^build"], "cache": true },
    "test:integration": { "dependsOn": ["^build"], "cache": false }
  }
}
```

---

## 4. Verification Checklist

- [ ] `apps/web` and `apps/mobile` cannot resolve server-only packages (`@repo/db`, server secrets).
- [ ] `pnpm turbo run lint typecheck test build` executes cleanly from repo root with deterministic cache hits.
- [ ] Shared versions managed via `pnpm` `catalog:` (zero conflicting `zod`/`typescript` majors).
- [ ] `CODEOWNERS` protects `packages/contracts/`, `packages/db/`, `packages/auth/`, and `infra/`.
- [ ] CI runs affected tasks (`--filter=...[origin/main]`) for fast PR feedback and full build on `main`.
