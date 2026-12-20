# Domain Service Specification: `<ResourceName>Service`

> **Layer:** Application / Domain Service (framework-agnostic — zero Express/HTTP types)  
> **Owner:** `<TEAM_OR_ENGINEER>`  
> **Dependencies (Injected Interfaces):** `<ResourceName>Repository`, `AuditLogger`, `Clock`, `UnitOfWork`

---

## 1. Responsibilities & Boundaries

### Owns
- Enforcing domain invariants, state-machine transitions, and business rules.
- Verifying actor authorization and tenant ownership at the use-case boundary (defense in depth).
- Coordinating database transactions (`UnitOfWork`) and idempotency checks.
- Emitting typed domain events / audit records **after** commit (or via transactional outbox).

### Does NOT Own
- HTTP request parsing, status codes, headers, or cookie handling (controller layer).
- Raw SQL, connection pooling, or ORM model leakage (repository layer).
- UI formatting or client-side localization.

---

## 2. Public Methods & Contracts

| Method | Input DTO | Output DTO | Transaction | Required Permission |
|---|---|---|---|---|
| `create(ctx, input)` | `CreateResourceInput` | `ResourceDto` | Required (serializable/RC + unique) | `<resource>:create` |
| `getById(ctx, id)` | `string` (UUID) | `ResourceDto` | Read-only | `<resource>:read` |
| `list(ctx, filter)` | `ListResourceQuery` | `CursorPage<ResourceDto>` | Read-only | `<resource>:read` |
| `update(ctx, id, input)` | `UpdateResourceInput` | `ResourceDto` | Required (optimistic `version`) | `<resource>:update` |
| `archive(ctx, id, expectedVersion)` | `string`, `number` | `void` | Required (soft delete + audit) | `<resource>:delete` |

---

## 3. State Machine & Invariants

```text
draft ──(activate)──▶ active ──(archive)──▶ archived
  └───────────────────(archive)──▶ archived
```

- Transition from `archived` to any other state is **forbidden** (`ConflictError`).
- `amountMinor` must be a safe non-negative integer (`Number.isSafeInteger`).
- `currency` is immutable once status leaves `draft`.
- Cross-tenant references return `NotFoundError` (never disclose whether the ID exists elsewhere).

---

## 4. Failure Modes & Error Mapping

| Failure Condition | Domain Error Class | Recovery / Mitigation |
|---|---|---|
| Duplicate `(tenantId, externalRef)` | `ConflictError` | Return existing resource when `Idempotency-Key` matches; else `409` |
| Stale optimistic lock `version` | `ConflictError` | Caller re-reads latest state and retries |
| Invalid state transition | `ConflictError` | Log transition attempt with correlation ID |
| Missing role / scope | `ForbiddenError` | Deny before hitting repository |
| Outbox / downstream timeout | `ServiceUnavailableError` | Keep DB commit intact; retry asynchronously with exponential backoff |

---

## 5. Verification Strategy

- **Unit tests (mocked ports):** State transitions, authorization denials, integer-money math, optimistic conflict.
- **Integration tests (real DB):** Transaction rollback on mid-flight error, unique constraint conflict mapping, RLS isolation.
- **Concurrency test:** Two parallel `update()` calls with same `version` yield exactly one success and one `ConflictError`.
