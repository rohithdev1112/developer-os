# Stack Blueprint: MERN (MongoDB, Express, React, Node.js)

> **Purpose:** End-to-end production architecture, folder layout, security posture, and operational blueprint for TypeScript MERN systems.  
> **Quick loader:** [../contexts/mern.md](../contexts/mern.md) | **MongoDB specifics:** [mongodb.md](./mongodb.md).

---

## 1. Reference Monorepo Layout

```text
apps/
├── api/                          # Express 5 + Node 22 + TypeScript
│   └── src/
│       ├── config/env.ts         # Zod-validated frozen env
│       ├── shared/               # logger (pino), errors (RFC 9457), mongo client, redis, crypto
│       ├── middleware/           # requestId, auth, rbac, validate, rateLimit, errorHandler
│       ├── modules/
│       │   └── catalog/
│       │       ├── domain/       # Pure types, rules, domain errors
│       │       ├── application/  # Use cases & port interfaces
│       │       ├── infrastructure/# MongoDB repository & indexes
│       │       ├── presentation/ # Express router, Zod schemas, response DTO mapper
│       │       └── __tests__/    # Unit + real MongoDB integration tests
│       ├── app.ts                # Express app assembly (exportable for Supertest)
│       └── server.ts             # HTTP server + graceful SIGTERM shutdown
└── web/                          # React 19 + Vite + TypeScript + Tailwind
    └── src/
        ├── app/                  # Router, providers (QueryClient, ErrorBoundary, Auth)
        ├── components/ui/        # Accessible primitives (Radix + cva)
        ├── features/<domain>/    # API hooks, Zod forms, views (4 states)
        └── lib/                  # Typed fetch client (credentials: "include"), formatters
packages/
└── contracts/                    # Shared Zod DTOs & error code constants (no server secrets!)
```

---

## 2. Core Technical Decisions

| Layer | Standard Choice | Key Constraint |
|---|---|---|
| API Transport | Express 5 + Helmet + Pino + Redis rate limit | Raw-body route before `express.json({ limit: "100kb" })` |
| Auth | Opaque `HttpOnly; Secure; SameSite=Lax` sessions (Redis) | Refresh rotation + CSRF protection; never `localStorage` |
| Database | MongoDB 7+ replica set (official driver or Mongoose strict) | Explicit `tenant_id` on every filter, `$jsonSchema`, strip `$` operators |
| Caching / Jobs | Redis 7+ + BullMQ | Tenant-prefixed keys `t:${tenantId}:...`; idempotent job handlers |
| Frontend State | TanStack Query v5 + React Hook Form + Zod + minimal Zustand | URL params for filters/pagination; zero `useEffect` fetch loops |
| Deployment | Multi-stage non-root Docker + reverse proxy (TLS 1.3) | Separate `api` build & static CDN-served `web` dist |

---

## 3. When NOT to Use Pure MERN
- **Double-entry accounting, multi-line ERP billing, heavy relational reporting:** Swap MongoDB for **PostgreSQL** ([postgresql.md](./postgresql.md)) while keeping Express/Node + React.
- **Public SEO-critical marketing/e-commerce sites:** Prefer **Next.js** ([nextjs.md](./nextjs.md)) for SSR/ISR and metadata control.

---

## 4. Operational Readiness Checklist
- [ ] `app.ts` decoupled from `server.ts` so Supertest tests full middleware stack without port collisions.
- [ ] `/health/live` and `/health/ready` wired to container orchestrator probes.
- [ ] MongoDB indexes created via explicit migration/bootstrap script (`autoIndex: false` in prod).
- [ ] Outbound HTTP timeouts, graceful shutdown draining, structured JSON logs with secret redaction verified.
