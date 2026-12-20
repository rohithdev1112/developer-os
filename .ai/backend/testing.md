# Backend Testing Strategy & Quality Gates Standard

> **Scope:** Unit, repository/database integration (Testcontainers), API contract, cross-tenant security, concurrency, webhook, and load testing.  
> **Companion Specs:** [openapi.md](./openapi.md) · [multi-tenancy.md](./multi-tenancy.md) · [idempotency.md](./idempotency.md) · [error-handling.md](./error-handling.md)

---

## 1. Test Pyramid for Production Backends

| Layer | Ratio | Runs Against | Goal |
|---|---|---|---|
| **Unit Tests** | ~60% | Pure domain functions, state machines, money/tax math, RBAC policies, Zod schemas | Fast (`< 5s`), exhaustive edge-case coverage, zero I/O mocks |
| **Integration Tests** | ~30% | Real PostgreSQL + Redis (via Testcontainers or ephemeral CI services) | Proves SQL syntax, constraints, RLS, migrations, idempotency, outbox, cache TTLs |
| **API / Contract Tests** | ~10% | `createApp()` via Supertest against real DB | Verifies HTTP status codes, RFC 9457 error shapes, headers, OpenAPI 3.1 conformance |
| **Security & Concurrency** | Targeted Suite | Real DB + parallel `Promise.all` requests | Proves Tenant A cannot touch Tenant B, no double-spend, no lost updates |

**Anti-pattern:** Mocking `pg` / Prisma / ORM query builders in repository tests proves nothing about actual SQL, foreign keys, RLS policies, or serialization errors!

---

## 2. Mandatory Test Categories for Every Feature

1. **Happy path + exact DTO contract:** Assert status, `Location`/`ETag` headers, exact serialized keys (no accidental extra DB columns).
2. **Validation boundary tests:** Missing required fields, unknown extra keys (`.strict()` rejects mass assignment), oversized strings/arrays, negative/float amounts, malformed UUIDs.
3. **Authorization & BOLA/IDOR matrix:**
   - Unauthenticated → `401`
   - Authenticated wrong role → `403`
   - Authenticated **Tenant A** accessing **Tenant B** resource ID (GET, PATCH, DELETE, LIST, bulk, include) → `404` / `403`
4. **State machine & concurrency tests:**
   - Illegal state transitions (`paid → draft`) → `409`
   - Stale `If-Match` version → `412`
   - Parallel identical `Idempotency-Key` calls (`Promise.all([post(), post()])`) → side effect runs **exactly once**, second gets `200`/`201` replay or `409` concurrent
   - Parallel double-refund / double-debit → exactly one succeeds, DB constraint holds
5. **Webhook & Outbox tests:**
   - Tampered HMAC signature → `401`, zero DB writes
   - Expired timestamp (`> 300s`) → `401`
   - Duplicate `provider_event_id` → `200`, side effect runs **exactly once**
   - Transaction rollback leaves **zero** orphan outbox events
6. **Direct RLS verification test:** Query tenant-scoped table using `app_runtime` role without `app.tenant_id` set → returns `0` rows and throws on `INSERT`.

---

## 3. Isolated Test Harness Principles

- Use **per-test/per-worker isolated databases or schema/transaction rollback** so tests run deterministically in parallel with zero ordering dependencies.
- Freeze time via injected `Clock` (preferred) rather than `sleep()` calls.
- Test external gateways (Stripe, Resend, S3) via recorded contract fixtures or local fake HTTP servers (MSW / WireMock / MinIO) — **never** call live third-party APIs in CI.
- **Zero flaky retries masking real bugs:** Treat a flaky test like a P2 bug; fix the underlying race condition rather than adding `retry: 3`.

---

## 4. Load & Performance Gate

Before launching high-traffic endpoints or major migrations:
- Run **k6** (or Artillery) smoke + spike + soak scripts matching realistic tenant distribution (including one skewed "whale" tenant).
- Assert SLO gates: error rate `< 0.1%`, p95 `< 200 ms`, p99 `< 500 ms` on core OLTP reads/writes, stable heap memory (no upward leak slope over 15 min soak), bounded DB pool wait time.
- Run `EXPLAIN (ANALYZE, BUFFERS)` on every new hot query against realistic seeded row counts (`100k–1M+` rows) to verify index scans instead of sequential scans.

---

## 5. CI Enforcement

Every PR runs:
1. `typecheck` (`tsc --noEmit`) + `lint` (ESLint / PHPStan L8)
2. Unit tests (with coverage on `*.domain.ts` `>= 90%`)
3. Integration + Contract + Cross-Tenant Isolation suite (real PG + Redis)
4. Migration up → down → up round-trip test
5. `oasdiff` breaking-change check + `gitleaks` secret scan + dependency audit
