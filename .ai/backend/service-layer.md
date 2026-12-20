# Service Layer & Domain Use-Case Standard

> **Scope:** Business-logic orchestration, transaction boundaries, authorization enforcement, transactional outbox emission, and pure domain modeling.  
> **Companion Specs:** [repository-pattern.md](./repository-pattern.md) · [database-integration.md](./database-integration.md) · [error-handling.md](./error-handling.md) · [file-structure.md](./file-structure.md)

---

## 1. Responsibilities & Strict Boundaries

| Layer | Owns | Must NEVER Do |
|---|---|---|
| **Controller** | HTTP parsing, headers, status codes, DTO mapping | Business rules, SQL, transactions, SDK calls |
| **Service (Use-Case)** | Authz check, workflow orchestration, transaction + outbox boundary, cross-port coordination | Touch `req`/`res`, construct raw SQL, read `process.env` |
| **Domain** | Pure state machines, invariants, money/tax calculations, value objects | Any I/O (DB, HTTP, clock without injected `Clock`, `Math.random`) |
| **Repository** | Parameterized persistence, RLS context, row locking, DB error translation | Enforce business workflow policies, send emails, call external payment APIs |

---

## 2. Constructor Dependency Injection (Testable, Zero Singletons)

Accept interfaces (ports) via constructor injection so unit tests substitute fast in-memory fakes and integration tests wire real PostgreSQL/Redis adapters — no fragile global module mocking.

```ts
import type { AuthContext } from '../../shared/auth/auth-context.js';
import { assertPermission } from '../../shared/auth/auth-context.js';
import type { UnitOfWork, OutboxWriter, Clock } from '../../shared/db/ports.js';
import type { InvoiceRepository } from './invoices.repository.js';
import { transitionInvoiceStatus } from './invoices.domain.js';
import { Errors } from '../../shared/errors/app-error.js';

export interface IssueInvoiceCommand {
  readonly invoiceId: string;
  readonly expectedVersion: number;
}

export interface InvoiceDto {
  readonly id: string;
  readonly number: string;
  readonly status: 'draft' | 'issued' | 'partially_paid' | 'paid' | 'void';
  readonly totalMinor: string;
  readonly currency: string;
  readonly version: number;
  readonly issuedAt: string | null;
}

export class InvoiceService {
  constructor(
    private readonly uow: UnitOfWork,
    private readonly invoices: InvoiceRepository,
    private readonly outbox: OutboxWriter,
    private readonly clock: Clock,
  ) {}

  async issueInvoice(ctx: AuthContext, cmd: IssueInvoiceCommand): Promise<InvoiceDto> {
    assertPermission(ctx, 'invoice:issue');

    return this.uow.runInTenantTx(ctx.tenantId, async (tx) => {
      const invoice = await this.invoices.findByIdForUpdate(tx, ctx.tenantId, cmd.invoiceId);
      if (!invoice) {
        throw Errors.notFound('Invoice');
      }
      if (invoice.version !== cmd.expectedVersion) {
        throw Errors.preconditionFailed(`"v${invoice.version}"`);
      }

      const issuedAt = this.clock.now();
      // Pure domain transition validates invariants (non-empty lines, positive total, legal state)
      const next = transitionInvoiceStatus(invoice, 'issue', { issuedAt, actorId: ctx.userId });
      const invoiceNumber = await this.invoices.allocateSequentialNumber(tx, ctx.tenantId, issuedAt);

      const saved = await this.invoices.saveIssued(tx, ctx.tenantId, {
        id: next.id,
        expectedVersion: invoice.version,
        number: invoiceNumber,
        issuedAt,
        status: next.status,
      });

      // Atomic outbox event guarantees downstream ledger posting, PDF render & email delivery
      await this.outbox.enqueue(tx, {
        tenantId: ctx.tenantId,
        eventType: 'invoice.issued.v1',
        aggregateType: 'invoice',
        aggregateId: saved.id,
        payload: {
          invoiceId: saved.id,
          invoiceNumber: saved.number,
          customerId: saved.customerId,
          totalMinor: saved.totalMinor.toString(),
          currency: saved.currency,
          issuedAt: issuedAt.toISOString(),
          actorId: ctx.userId,
        },
      });

      return toInvoiceDto(saved);
    });
  }
}
```

---

## 3. Core Service-Layer Rules

1. **Always check authorization first** (at the top of the use-case method, not merely in the Express router), because services can also be invoked from CLI scripts, GraphQL, or background jobs.
2. **One transaction per aggregate command.** Commit state change + audit log + transactional outbox row atomically in the same DB transaction.
3. **Never perform external network I/O inside a DB transaction.** Holding a row lock / connection pool slot while waiting on Stripe, SMTP, or S3 exhausts the pool under latency spikes. Use the transactional outbox or two-phase DB-tx → external call → DB-tx pattern.
4. **Never return mutable ORM/database entities across the boundary.** Always map to explicit read-only DTOs (`toInvoiceDto`) so newly added sensitive DB columns (e.g., `internalNotes`, `passwordHash`) can never accidentally leak in API responses.
5. **Inject `Clock` and `IdGenerator`.** Makes expiration, grace-period, due-date, and deterministic ID tests 100% reproducible without `setSystemTime` flakiness.
6. **Avoid anemic "pass-through" bloat.** If a pure read query has zero business logic, a dedicated query handler (`ListInvoicesQuery`) is cleaner than stuffing 20 trivial methods into one 1,200-line `InvoiceService`. Split services by use-case cohesion (`<= 400` lines target).

---

## 4. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| External HTTP call inside DB transaction | Pool exhaustion under slow upstream; always move side effects to outbox or outside tx. |
| Authz bypassed when service called by worker | Enforce `assertPermission` / explicit system policy inside service layer itself. |
| Silent dual-write inconsistency (DB ok, queue failed) | Always write events to transactional outbox table inside the same DB commit. |
| Accidental PII leak via returning raw DB entity | Explicit allow-listed DTO mappers tested against OpenAPI response schema. |
| Race condition on balance/status check | Use `SELECT ... FOR UPDATE` or optimistic version predicate `WHERE version = $expected`. |
