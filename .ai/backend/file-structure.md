# Backend Project & Module File Structure Standard

> **Scope:** Feature-sliced Clean Architecture folder layout for Node.js/Express/TypeScript APIs and worker processes.  
> **Companion Specs:** [service-layer.md](./service-layer.md) · [repository-pattern.md](./repository-pattern.md) · [express.md](./express.md) · [config.md](./config.md)

---

## 1. Modular Monolith First (Feature-Sliced Clean Architecture)

Organize by **domain bounded context** (vertical slice), **not** flat global technical buckets (`controllers/`, `services/`, `models/` with 80 files each). Keep boundaries enforced so any module can be extracted into a service later if scale genuinely demands it.

```text
backend/
├── src/
│   ├── app.ts                         # Pure Express app factory (no .listen)
│   ├── server.ts                      # HTTP bootstrap, timeouts, graceful shutdown
│   ├── worker.ts                      # Dedicated background job & outbox worker entry
│   ├── config/
│   │   ├── env.ts                     # Zod-parsed immutable env config (fail-fast)
│   │   └── telemetry.ts               # OpenTelemetry tracer/meter bootstrap
│   ├── shared/                        # Cross-cutting infrastructure (zero business rules)
│   │   ├── auth/                      # JWT/session middleware, RBAC helpers, AuthContext
│   │   ├── db/                        # pg Pool, withTenantTransaction, outbox writer
│   │   ├── cache/                     # Redis client, tenant key builder, lock helpers
│   │   ├── errors/                    # AppError, RFC 9457 global handler
│   │   ├── http/                      # validateRequest, idempotency, rate-limiter, pagination
│   │   ├── logging/                   # Pino logger, redaction rules, AsyncLocalStorage
│   │   ├── money/                     # Minor-unit bigint math, ISO-4217 table, allocator
│   │   └── storage/                   # S3/R2 signed URL adapter
│   └── modules/
│       ├── invoices/                  # Bounded context
│       │   ├── index.ts               # Public module facade (exported contract ONLY)
│       │   ├── invoices.routes.ts     # Express router wiring middleware → controller
│       │   ├── invoices.controller.ts # Thin HTTP adapter (DTO in/out, status, headers)
│       │   ├── invoices.schemas.ts    # Zod request/response/OpenAPI schemas
│       │   ├── invoices.service.ts    # Use-cases, orchestration, authz, transactions
│       │   ├── invoices.domain.ts     # Pure entities, value objects, state machine
│       │   ├── invoices.repository.ts # Repository interface + PostgreSQL implementation
│       │   ├── invoices.events.ts     # Versioned domain outbox event schemas
│       │   └── __tests__/
│       │       ├── invoices.domain.test.ts
│       │       ├── invoices.service.test.ts
│       │       └── invoices.api.int.test.ts
│       ├── ledger/
│       ├── customers/
│       ├── payments/
│       ├── webhooks/
│       └── auth/
├── migrations/                        # Reversible SQL migrations (expand-contract)
├── openapi/                           # Generated openapi.json committed for CI diffing
├── tests/
│   ├── setup/                         # Testcontainers PG/Redis bootstrap
│   ├── security/                      # Cross-tenant isolation suite (Tenant A vs Tenant B)
│   └── contracts/                     # OpenAPI response validation tests
├── Dockerfile                         # Multi-stage hardened non-root image
├── package.json
└── tsconfig.json
```

---

## 2. Dependency Direction Rules (Enforced via ESLint)

```text
routes → controller → service → domain ← (pure, zero I/O imports)
                         ↓
                     repository → shared/db
                         ↓
                     outbox/adapters → shared/cache, shared/storage, external SDKs
```

- **Strictly forbidden imports:**
  - `*.domain.ts` importing `express`, `pg`, `ioredis`, `stripe`, or `process.env`.
  - `*.controller.ts` importing `*.repository.ts` or `shared/db` directly.
  - Module A importing deep internals of Module B (`modules/ledger/ledger.repository.ts`). Cross-module calls **must** go through Module B's public `index.ts` facade or asynchronous outbox events!
  - Circular imports between modules (enforce with `eslint-plugin-import/no-cycle` or `dependency-cruiser`).

---

## 3. Naming Conventions

- Files: `kebab-case` with explicit role suffix (`invoice-numbering.service.ts`, `invoices.repository.ts`, `invoices.schemas.ts`).
- Database tables & columns: `snake_case` plural tables (`invoice_lines`), explicit suffix `_minor` for integer currency, `_at` for `TIMESTAMPTZ`, `_date` for `DATE`.
- API JSON properties: `camelCase` (`unitPriceMinor`, `dueDate`, `createdAt`).
- Environment variables: `UPPER_SNAKE_CASE` validated in `src/config/env.ts` only — never read `process.env` scattered across modules.

---

## 4. Operational Guardrails

- Keep `src/app.ts` and `src/worker.ts` as **separate deployable entry points** from the same codebase so CPU/memory-heavy queue workers scale independently and never degrade HTTP API latency.
- Enforce dependency boundary rules automatically in CI with `dependency-cruiser` (fail PR on illegal cross-layer or cyclic imports).
