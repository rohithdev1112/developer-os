# Architecture & Code Anti-Patterns Reference

> **Scope:** Hard rejection list for code reviews, architecture reviews, and AI code generation. Any `BLOCKER` or `HIGH` occurrence must be resolved before merge.

---

## 1. Architectural Anti-Patterns

| Anti-Pattern | Severity | Failure / Exploit Mode | Remediation |
|---|---|---|---|
| **Big Ball of Mud** | `HIGH` | Every change breaks unrelated modules; impossible to reason about blast radius or test in isolation. | Introduce feature-first modular monolith boundaries + CI dependency rules. |
| **Distributed Monolith** | `HIGH` | Synchronous HTTP chains across microservices; coupled deploys; partial failure storms; worst of both worlds. | Consolidate tightly coupled contexts or convert cross-context sync calls to async Outbox events. |
| **Shared Database Integration** | `BLOCKER` | Multiple services/modules write directly to the same table; schema changes silently break consumers; bypasses domain invariants. | Assign single write owner per table; communicate via public facade or events. |
| **Smart UI / Fat Controller** | `HIGH` | Business rules, SQL, auth, and HTTP formatting live in route handlers or React components. Impossible to reuse or unit test. | Extract Application Use Case + Domain Entity/Policy + Repository adapter. |
| **Anemic Domain Model (on Core Domains)** | `MEDIUM` | Entities are raw bags of public getters/setters; invariants scatter across 12 services and drift out of sync. | Encapsulate state transitions and invariants inside Aggregate methods. |
| **Golden Hammer / Premature Microservices** | `MEDIUM` | Spinning up Kafka/K8s/8 services for a 2-engineer CRUD app destroys delivery velocity and reliability. | Default to Modular Monolith + Postgres + simple durable job queue until metrics justify splitting. |
| **Layer-Skipper** | `HIGH` | Controller imports ORM model directly, bypassing authorization/audit/validation inside Application layer. | Enforce boundary lint rules blocking `presentation -> infrastructure/persistence`. |

---

## 2. Security & Multi-Tenancy Anti-Patterns

| Anti-Pattern | Severity | Failure / Exploit Mode | Remediation |
|---|---|---|---|
| **Client-Supplied Authority** | `BLOCKER` | Trusting `tenantId`, `userId`, `role`, `price`, `discount`, or `status` from request body/query/headers. | Derive `tenantId`/`userId`/`role` from verified server session; recompute totals/prices server-side. |
| **Missing Tenant Predicate** | `BLOCKER` | Querying `WHERE id = $1` without `AND tenant_id = $2` (cross-tenant BOLA/IDOR breach). | Enforce tenant scope in repository port contract + PostgreSQL RLS defense-in-depth. |
| **Global Mutable Context** | `BLOCKER` | Caching current user/tenant in module-level variable across `await` boundaries leaks data between concurrent requests. | Pass `ActorContext` explicitly or use `AsyncLocalStorage` strictly for telemetry correlation (not sole authz). |
| **Mass Assignment** | `HIGH` | Spreading `req.body` into `prisma.user.update({ data: req.body })` allows attackers to set `isAdmin: true`. | Validate with strict Zod schema (`.strict()` / allowlist pick) and map explicit fields. |

---

## 3. Data & Concurrency Anti-Patterns

| Anti-Pattern | Severity | Failure / Exploit Mode | Remediation |
|---|---|---|---|
| **IEEE-754 Floating-Point Money** | `BLOCKER` | `0.1 + 0.2 !== 0.3`; rounding drift corrupts invoices, taxes, and general ledger balances. | Store/calculate integer minor units (`bigint`) or fixed-precision `DECIMAL`/`NUMERIC`. |
| **Dual-Write Without Outbox** | `HIGH` | `await db.save()` succeeds, then `await queue.publish()` crashes — silent permanent inconsistency. | Persist state + outbox event in the same DB transaction; publish asynchronously. |
| **Check-Then-Act Race (TOCTOU)** | `HIGH` | `SELECT balance -> if >= amt -> UPDATE balance` allows double-spend under concurrent requests. | Atomic conditional `UPDATE ... WHERE balance >= $amt`, `SELECT ... FOR UPDATE`, or optimistic `version` check. |
| **N+1 Query Loop** | `HIGH` | Loading 100 orders then executing 100 separate SQL queries inside a loop saturates DB connections. | Batch fetch (`WHERE id = ANY($1)`), eager load bounded relations, or SQL JOIN projection. |
| **Unbounded Query / Missing Pagination** | `HIGH` | `SELECT * FROM events WHERE tenant_id = $1` OOMs API worker and locks DB I/O. | Explicit column list + mandatory cursor pagination + hard `limit` ceiling (default 50, max 100). |
| **Destructive Single-Deploy Migration** | `HIGH` | Renaming/dropping a column immediately crashes old app containers during rolling deploy. | Use expand-contract migration across 2+ deployments. |

---

## 4. Maintainability Anti-Patterns

- **Speculative Generality ("Framework Building"):** Building custom plugin engines, generic rule DSLs, or dynamic code evaluators before 3 concrete use cases exist.
- **God File / God Utils:** `helpers.ts` / `common.php` exceeding 500 lines mixing dates, currency, HTTP, and strings.
- **Boolean Flag Explosion:** `sendReport(user, true, false, true, false)` instead of explicit options object or distinct named functions.
- **Swallowed Exceptions:** Empty `catch {}` or returning `null`/`[]`/`200 OK` on database/upstream failure hides outages and corrupts state.
- **Magic Strings & Numbers:** Raw `'pending'`, `86400000`, `0.18` scattered instead of typed enums/unions and named domain constants.

---

## 5. Verification Checklist

- [ ] Diff checked against all `BLOCKER` items (shared DB writes, client authority, missing tenant scope, float money, dual writes, TOCTOU races).
- [ ] Zero `req.body` pass-throughs to ORM/SQL mutations.
- [ ] Zero N+1 loops or unbounded list queries introduced.
- [ ] Zero empty catch blocks or silent error-to-`200 OK` conversions.
