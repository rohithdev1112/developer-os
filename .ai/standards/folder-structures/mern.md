# Folder Structure Blueprint: MERN Stack (MongoDB, Express, React, Node.js)

> **Scope:** Production TypeScript MERN workspace with strict Clean Architecture boundaries, Zod validation, modular monolith backend, and feature-first Vite React SPA.  
> **Default:** Use **pnpm workspaces** (or Turborepo for larger monorepos) with shared typed API contracts.

---

## 1. Canonical Directory Tree

```text
mern-app/
├── apps/
│   ├── api/                                  # Express + Node.js + TypeScript (Modular Monolith)
│   │   ├── src/
│   │   │   ├── bootstrap/
│   │   │   │   ├── container.ts              # Composition Root (DI wiring)
│   │   │   │   ├── server.ts                 # HTTP listen + graceful SIGTERM shutdown
│   │   │   │   ├── express-app.ts            # Helmet, CORS, compression, rate limit, request-id
│   │   │   │   └── telemetry.ts              # OpenTelemetry + Pino logger init
│   │   │   ├── config/
│   │   │   │   └── env.ts                    # Zod fail-fast env validation
│   │   │   ├── shared/
│   │   │   │   ├── errors/app-error.ts       # Base error hierarchy + RFC 9457 mapper
│   │   │   │   ├── kernel/                   # TenantId, Money, ClockPort, Result
│   │   │   │   └── middleware/               # auth, tenant, validate, error-handler, rate-limit
│   │   │   ├── modules/
│   │   │   │   └── orders/
│   │   │   │       ├── index.ts              # PUBLIC facade & exported types ONLY
│   │   │   │       ├── domain/
│   │   │   │       │   ├── order.entity.ts
│   │   │   │       │   └── order.errors.ts
│   │   │   │       ├── application/
│   │   │   │       │   ├── ports/order.repository.ts
│   │   │   │       │   ├── commands/place-order.handler.ts
│   │   │   │       │   └── queries/list-orders.handler.ts
│   │   │   │       ├── infrastructure/
│   │   │   │       │   ├── order.mongo-schema.ts   # Mongoose/driver schema + indexes
│   │   │   │       │   ├── order.mapper.ts
│   │   │   │       │   └── mongo-order.repository.ts
│   │   │   │       └── presentation/
│   │   │   │           ├── order.routes.ts
│   │   │   │           ├── order.controller.ts
│   │   │   │           └── order.schemas.ts        # Zod body/query/params (strict)
│   │   │   └── jobs/                         # BullMQ/outbox workers (separate entrypoint)
│   │   ├── tests/
│   │   │   ├── integration/                  # Real MongoDB replica set (Testcontainers)
│   │   │   └── contracts/
│   │   └── package.json
│   └── web/                                  # React + Vite + TypeScript SPA
│       ├── src/
│       │   ├── app/                          # Providers (QueryClient, Auth, Router, ErrorBoundary)
│       │   ├── shared/
│       │   │   ├── api/http-client.ts        # Credentials cookie, CSRF, Problem Details parser
│       │   │   ├── ui/                       # Design system primitives (Button, Dialog, Table)
│       │   │   └── lib/                      # Typed formatters (currency, date)
│       │   └── features/
│       │       └── orders/
│       │           ├── api/orders.queries.ts # TanStack Query keys, hooks, mutations
│       │           ├── components/           # Feature UI components
│       │           ├── pages/                # Route-level pages (lazy loaded)
│       │           └── index.ts              # Public feature exports
│       └── package.json
├── packages/
│   └── contracts/                            # Shared Zod schemas / OpenAPI generated TS types
├── .env.example
└── pnpm-workspace.yaml
```

---

## 2. Boundary & Security Rules

| Layer | Rule |
|---|---|
| **MongoDB / Mongoose** | Always enable `sanitizeFilter` / strict query schemas; **never** pass raw `req.body` or `req.query` objects to `.find()` / `.updateOne()` (blocks NoSQL `$ne`/`$gt`/`$where` operator injection). |
| **Multi-document writes** | MongoDB transactions require a **replica set** (even in local Docker/CI Testcontainers). |
| **Indexes & Tenant Scope** | Every collection includes `{ tenantId: 1, ... }` compound indexes matching query predicates and `ORDER BY`. |
| **Auth Tokens** | `HttpOnly`, `Secure`, `SameSite=Lax/Strict` session cookies — **never** store JWTs in `localStorage`. |
| **Express Error Handler** | Async route wrapper (or Express 5 native async) forwarding every thrown error to centralized RFC 9457 error middleware. |

---

## 3. Verification Checklist

- [ ] `apps/api/src/modules/*/presentation` never imports Mongoose models directly.
- [ ] `apps/web` never imports backend runtime code — only `packages/contracts` pure schemas/types.
- [ ] Every Mongoose schema explicitly declares `tenantId`, timestamps, optimistic `versionKey`, and compound indexes.
- [ ] Helmet, strict CORS allowlist, body size limit (`express.json({ limit: '1mb' })`), and rate limiting registered before routes.
- [ ] Integration tests run against real MongoDB replica set container (not mocked Mongoose).
