# Project Blueprint: MERN Stack (MongoDB + Express + React + Node.js TS)

> **Runtime:** Node.js 22 LTS, TypeScript 5.7+ strict (`tsconfig.base.json`), pnpm workspaces  
> **Database:** MongoDB 7+ (replica set for transactions), Redis (sessions/rate limit/queues)  
> **Frontend:** React 19 + Vite + TanStack Query + Zod + Tailwind CSS

---

## 1. Repository Layout

```text
<project-name>/
├── apps/
│   ├── api/                      # Express TS REST API (Clean Architecture)
│   │   ├── src/
│   │   │   ├── config/           # env-schema-template.ts
│   │   │   ├── modules/<domain>/ # routes, controller, service, repository, schema
│   │   │   ├── middleware/       # auth, tenant, rate-limit, error-handler
│   │   │   ├── app.ts            # express-app-template.ts
│   │   │   └── server.ts         # bootstrap + graceful shutdown
│   │   └── tests/                # unit + integration (mongodb-memory-server / Testcontainers)
│   └── web/                      # React + Vite SPA
│       └── src/
│           ├── app/              # router, query client, error boundaries
│           ├── features/<domain>/
│           ├── shared/           # api-client-template.ts, UI primitives
│           └── main.tsx
├── packages/
│   └── contracts/                # Shared Zod schemas & OpenAPI types (zero Node-only imports)
├── docker/                       # Multi-stage non-root Dockerfiles + compose.yml
└── .github/workflows/            # lint, typecheck, test, build, gitleaks, SCA
```

---

## 2. MongoDB Hardening & Modeling Rules

- **Strict schema validation** at both Zod boundary AND MongoDB `$jsonSchema` collection validators.
- **No raw query injection:** Reject keys starting with `$` or containing `.`; never pass `req.body` directly into `find()` or `updateOne()`.
- **Tenant isolation:** Every tenant-owned document contains indexed `tenantId` (`ObjectId` or UUID); every query includes `{ tenantId }`.
- **Compound indexes:** Leading `tenantId`, equality predicates, sort key, range key (ESR rule).
- **Pagination:** Keyset/cursor pagination on `(createdAt, _id)` — never unbounded `skip()` on large collections.
- **Money:** Store integer minor units (`Int64` / `Long`) or `Decimal128` — never JS `float`.

---

## 3. Auth & API Security Baseline

- Passwords hashed with **Argon2id** (or bcrypt cost >= 12).
- Short-lived access JWT (15m) + rotating opaque refresh token stored hashed in MongoDB/Redis inside `HttpOnly; Secure; SameSite=Lax` cookie.
- Explicit CORS origin allowlist (`credentials: true`), Helmet headers, CSRF protection for cookie mutations.
- RFC 9457 Problem Details error responses, correlation IDs (`X-Request-Id`), Pino structured JSON logging with secret/PII redaction.

---

## 4. Verification Commands

```bash
pnpm run typecheck
pnpm run lint
pnpm run test
pnpm run build
gitleaks detect --config .gitleaks.toml
```
