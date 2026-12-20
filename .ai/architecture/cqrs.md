# CQRS (Command Query Responsibility Segregation) Standard

> **Scope:** Separation of write paths (Commands) and read paths (Queries) without premature event-sourcing complexity.  
> **Default Stance:** Adopt **Logical CQRS** (separate handlers, DTOs, and query adapters against the same database) broadly. Adopt **Physical Read/Write Split** or **Event Sourcing** only with measured evidence and an approved ADR.

---

## 1. Maturity Spectrum & Decision Matrix

| Level | Topology | Consistency | When to Use | Avoid When |
|---|---|---|---|---|
| **L1: Logical CQRS** | Separate `CommandHandler` (uses Domain Aggregate) & `QueryHandler` (uses direct SQL/projection) over **same DB** | Strong (immediate) | Default for most enterprise CRM/ERP/SaaS modules | Trivial single-table config CRUD |
| **L2: Read Replica / Materialized Views** | Commands write to Primary; Queries hit Read Replica or DB materialized views/denormalized projection tables | Slight lag (ms–sec) | High read:write ratio (>10:1), complex dashboards, multi-join search grids | Read-your-own-write critical UX (use Primary post-mutation) |
| **L3: Async Event-Driven Read Store** | Outbox -> Queue -> Dedicated Elasticsearch / OpenSearch / ClickHouse / Redis projection | Eventual (sec) | Full-text faceted search, time-series analytics, cross-module read aggregation | Small datasets where Postgres GIN/trigram handles <50ms p95 |
| **L4: Event Sourcing + CQRS** | Append-only event store as source of truth; state rebuilt from event stream | Eventual for projections | Immutable audit/ledger systems requiring full temporal replay & branching | Standard SaaS apps where snapshot state + audit log suffices |

---

## 2. Command vs. Query Contract Rules

| Dimension | Command | Query |
|---|---|---|
| **Intent** | Mutate state / trigger side effects | Read data only (strictly pure wrt domain state) |
| **Naming** | Imperative verb + noun (`IssueInvoiceCommand`, `ApprovePurchaseOrderCommand`) | Question/retrieval (`GetInvoiceByIdQuery`, `ListOverdueInvoicesQuery`) |
| **Return Value** | Minimal confirmation (`{ id, version, status }`) or `void` — **never** full bloated list views | Purpose-built flat `ReadModel` / DTO tailored to the screen/consumer |
| **Domain Layer Usage** | Loads & mutates full Aggregate Root, enforces invariants, emits events | **Bypasses Aggregate hydration**; projects directly from DB/view with tenant filter |
| **Transaction** | Explicit write transaction + optimistic lock + idempotency key (where required) | Read-only transaction / replica pool (no locks) |
| **Authorization** | RBAC/ABAC + tenant scope + object ownership | RBAC/ABAC + tenant scope + field-level masking (PII redaction) |
| **Caching** | Never cached (idempotency store only) | Safe to cache with tenant-scoped key + TTL/event invalidation |

---

## 3. Canonical Handler Interfaces (TypeScript)

```ts
export interface Command<TResult = void> {
  readonly __resultType?: TResult; // phantom type for handler inference
}

export interface CommandHandler<TCommand extends Command<TResult>, TResult> {
  execute(actor: ActorContext, command: TCommand): Promise<TResult>;
}

export interface Query<TResult> {
  readonly __resultType?: TResult;
}

export interface QueryHandler<TQuery extends Query<TResult>, TResult> {
  execute(actor: ActorContext, query: TQuery): Promise<TResult>;
}
```

### Handler Execution Pipeline (Middleware Order)
1. **Correlation & Telemetry:** Attach `requestId`, OpenTelemetry span, structured logger context.
2. **Input Validation:** Zod/DTO schema validation (reject unknown fields, bound pagination limits).
3. **Authentication & Tenant Guard:** Assert valid `ActorContext` with non-empty `tenantId`.
4. **Idempotency Guard (Commands only):** Check `idempotency_keys(tenant_id, key)` for mutating POST/payment/order commands.
5. **Authorization Policy:** Assert permission + resource ownership before mutating or returning rows.
6. **Execution:** Command runs inside Unit of Work + Outbox; Query executes parameterized read with `LIMIT` + cursor.
7. **Audit Logging (Commands only):** Record structured audit trail for sensitive state transitions.

---

## 4. Handling Read-Your-Own-Writes (Eventual Consistency)

When L2/L3 read stores lag behind writes:
- Return the authoritative `{ id, version, updatedAt }` from the command response so clients can update UI state immediately.
- Pass `minVersion` or route post-write `GET` requests within a short sticky window (e.g., 2–5s) to the **Primary** DB.
- Expose projection freshness (`asOf` / `lagMs`) in analytics/dashboard API responses.
- Never silently serve stale authorization/entitlement/balance state from a read replica — security and financial checks **always** read from Primary.

---

## 5. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Command leaks query responsibility (returning massive nested trees) | Enforce return type `{ id, version, status }`; fetch view via dedicated Query if needed |
| Query mutates state (e.g., "increment view count", "auto-expire invoice on read") | Move side effects to explicit Command or background scheduler |
| Projection falls behind or diverges from source of truth | Store `last_processed_event_seq` per projection; support idempotent full rebuild script |
| Unbounded list query blows memory / DB CPU | Mandatory cursor pagination (`limit <= 100`), indexed filter predicates, tenant scope |
| Duplicate command execution on network retry | Idempotency key table with unique `(tenant_id, idempotency_key)` + payload hash check |

---

## 6. Verification Checklist

- [ ] Every Query handler is strictly read-only and bypasses heavy Aggregate reconstitution for list/report views.
- [ ] Every Command handler enforces authorization, tenant scope, invariants, and optimistic concurrency.
- [ ] Security checks, quota enforcement, and financial balance reads always hit Primary (never stale replicas).
- [ ] L2/L3/L4 adoption is justified by an ADR with measured latency/load metrics.
- [ ] Read projections have documented rebuild/replay runbooks and lag alerting.
- [ ] List queries enforce max `limit` ceiling and indexed cursor pagination.
