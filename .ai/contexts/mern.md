# Context Loader: MERN Stack (MongoDB, Express, React, Node.js)

> **Purpose:** Compact, high-signal AI context loader for MERN / Express + React full-stack tasks.  
> **Deep blueprint:** [../stack/mern.md](../stack/mern.md) | **Rules:** [security.md](../rules/security.md), [typescript.md](../rules/typescript.md), [nodejs.md](../rules/nodejs.md), [express.md](../rules/express.md), [react.md](../rules/react.md), [api.md](../rules/api.md).

---

## Active Invariants (Always Enforce)

- **Language:** TypeScript strict (`tsconfig.base.json`), Node 22 LTS+, ESM (`node:` built-ins).
- **Backend pipeline:** `trust proxy` (explicit hop) → `helmet` → `requestId` + `pino-http` (redacted) → explicit `cors` allowlist → Redis rate limit → raw webhook parser (before JSON) → `express.json({ limit: "100kb" })` → versioned `/api/v1/` routers → RFC 9457 404 & central error handler.
- **Validation & AuthZ:** Zod `.strict()` on `params`, `query`, `body` **and** startup `env`. Every private route verifies session/JWT + RBAC permission + `tenantId` + object ownership.
- **MongoDB safety:** Zero raw `req.body`/`req.query` in filters (strip `$` operators, validate scalars). Always include `tenant_id` on tenant collections. Enable schema validation + compound indexes leading with `tenant_id`. Use replica-set transactions for multi-doc invariants (note: prefer PostgreSQL for double-entry accounting/billing).
- **React frontend:** TanStack Query for server state (no `useEffect` fetching), React Hook Form + Zod for forms, explicit 4 UI states (`loading`/`empty`/`error`/`success`), `HttpOnly` cookie auth (never `localStorage` tokens), WCAG 2.2 AA semantics.
- **Errors & Security:** RFC 9457 `application/problem+json` with `traceId`; never leak stack traces or internal DB errors; Argon2id/bcrypt>=12; CSPRNG tokens.

---

## Pre-Finish Verification

```bash
pnpm format:check
pnpm lint
pnpm exec tsc --noEmit
pnpm test
pnpm build
```
Confirm real-MongoDB integration tests prove tenant isolation, NoSQL operator rejection, validation `400`/`422`, and sanitized errors.
