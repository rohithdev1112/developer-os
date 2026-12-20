# Repository Pattern & Data Access Standard

> **Scope:** Clean persistence ports, parameterized SQL/MongoDB queries, tenant isolation, row locking, pagination, and infrastructure error translation.  
> **Companion Specs:** [database-integration.md](./database-integration.md) · [multi-tenancy.md](./multi-tenancy.md) · [service-layer.md](./service-layer.md)

---

## 1. Purpose & Boundaries

A repository presents a **collection-like, domain-typed persistence port** to the service layer while encapsulating all SQL/ORM/driver details, parameterized bindings, `tenant_id` scoping, optimistic locking, and driver error translation.

- Repositories **accept an explicit transaction/client handle (`DbSession`)** so multiple repositories compose atomically inside a single `UnitOfWork` transaction.
- Repositories **never** start/commit transactions themselves (the service layer owns the transaction boundary).
- Repositories **never** return ORM proxy instances or leak driver errors (`pg.DatabaseError`) directly to callers.

---

## 2. Explicit Column Lists & Parameterized Queries Only

- **Zero `SELECT *`:** Always project explicit column constants (`const INVOICE_COLUMNS = 'id, tenant_id, customer_id, ...'`) so schema changes, extra JSON blobs, or dropped columns never cause silent bloat or leaked attributes.
- **Zero string interpolation of values:** Always use positional bound parameters (`$1, $2, ...`).
- **Dynamic `ORDER BY` / filters:** Map exclusively through typed allow-list dictionaries (`SORT_MAP[sortKey]`).

```ts
import type { PoolClient } from 'pg';
import { Errors } from '../../shared/errors/app-error.js';

export interface InvoiceRecord {
  readonly id: string;
  readonly tenantId: string;
  readonly customerId: string;
  readonly number: string | null;
  readonly status: 'draft' | 'issued' | 'partially_paid' | 'paid' | 'void';
  readonly currency: string;
  readonly totalMinor: bigint;
  readonly version: number;
  readonly issuedAt: Date | null;
  readonly createdAt: Date;
}

export interface InvoiceRepository {
  findById(tx: PoolClient, tenantId: string, id: string): Promise<InvoiceRecord | null>;
  findByIdForUpdate(tx: PoolClient, tenantId: string, id: string): Promise<InvoiceRecord | null>;
  listCursor(
    tx: PoolClient,
    tenantId: string,
    params: { limit: number; cursor?: { createdAt: Date; id: string }; status?: readonly string[] },
  ): Promise<{ items: InvoiceRecord[]; hasMore: boolean }>;
  allocateSequentialNumber(tx: PoolClient, tenantId: string, issuedAt: Date): Promise<string>;
  saveIssued(
    tx: PoolClient,
    tenantId: string,
    update: { id: string; expectedVersion: number; number: string; issuedAt: Date; status: 'issued' },
  ): Promise<InvoiceRecord>;
}

const INVOICE_COLUMNS = `
  id, tenant_id, customer_id, invoice_number, status,
  currency, total_minor, version, issued_at, created_at
`;

interface InvoiceRow {
  id: string;
  tenant_id: string;
  customer_id: string;
  invoice_number: string | null;
  status: InvoiceRecord['status'];
  currency: string;
  total_minor: string; // pg returns BIGINT as string — never cast to Number!
  version: number;
  issued_at: Date | null;
  created_at: Date;
}

function mapInvoiceRow(row: InvoiceRow): InvoiceRecord {
  return {
    id: row.id,
    tenantId: row.tenant_id,
    customerId: row.customer_id,
    number: row.invoice_number,
    status: row.status,
    currency: row.currency,
    totalMinor: BigInt(row.total_minor),
    version: row.version,
    issuedAt: row.issued_at,
    createdAt: row.created_at,
  };
}

export class PgInvoiceRepository implements InvoiceRepository {
  async findById(tx: PoolClient, tenantId: string, id: string): Promise<InvoiceRecord | null> {
    const res = await tx.query<InvoiceRow>(
      `SELECT ${INVOICE_COLUMNS} FROM invoices WHERE tenant_id = $1 AND id = $2`,
      [tenantId, id],
    );
    const row = res.rows[0];
    return row ? mapInvoiceRow(row) : null;
  }

  async findByIdForUpdate(tx: PoolClient, tenantId: string, id: string): Promise<InvoiceRecord | null> {
    const res = await tx.query<InvoiceRow>(
      `SELECT ${INVOICE_COLUMNS} FROM invoices WHERE tenant_id = $1 AND id = $2 FOR UPDATE`,
      [tenantId, id],
    );
    const row = res.rows[0];
    return row ? mapInvoiceRow(row) : null;
  }

  async listCursor(
    tx: PoolClient,
    tenantId: string,
    params: { limit: number; cursor?: { createdAt: Date; id: string }; status?: readonly string[] },
  ): Promise<{ items: InvoiceRecord[]; hasMore: boolean }> {
    const values: unknown[] = [tenantId];
    const clauses: string[] = ['tenant_id = $1'];

    if (params.status && params.status.length > 0) {
      values.push(params.status);
      clauses.push(`status = ANY($${values.length}::text[])`);
    }
    if (params.cursor) {
      values.push(params.cursor.createdAt, params.cursor.id);
      clauses.push(`(created_at, id) < ($${values.length - 1}::timestamptz, $${values.length}::uuid)`);
    }
    values.push(params.limit + 1);

    const res = await tx.query<InvoiceRow>(
      `SELECT ${INVOICE_COLUMNS}
       FROM invoices
       WHERE ${clauses.join(' AND ')}
       ORDER BY created_at DESC, id DESC
       LIMIT $${values.length}`,
      values,
    );

    const hasMore = res.rows.length > params.limit;
    const sliced = hasMore ? res.rows.slice(0, params.limit) : res.rows;
    return { items: sliced.map(mapInvoiceRow), hasMore };
  }

  /** Gapless per-tenant fiscal year sequence using atomic row lock (safe for legal invoicing). */
  async allocateSequentialNumber(tx: PoolClient, tenantId: string, issuedAt: Date): Promise<string> {
    const fiscalYear = issuedAt.getUTCFullYear();
    const res = await tx.query<{ next_val: string }>(
      `INSERT INTO invoice_sequences (tenant_id, fiscal_year, next_val)
       VALUES ($1, $2, 1)
       ON CONFLICT (tenant_id, fiscal_year)
       DO UPDATE SET next_val = invoice_sequences.next_val + 1
       RETURNING next_val`,
      [tenantId, fiscalYear],
    );
    const seq = res.rows[0]?.next_val ?? '1';
    return `INV-${fiscalYear}-${seq.padStart(6, '0')}`;
  }

  async saveIssued(
    tx: PoolClient,
    tenantId: string,
    update: { id: string; expectedVersion: number; number: string; issuedAt: Date; status: 'issued' },
  ): Promise<InvoiceRecord> {
    const res = await tx.query<InvoiceRow>(
      `UPDATE invoices
       SET invoice_number = $4,
           issued_at = $5,
           status = $6,
           version = version + 1,
           updated_at = NOW()
       WHERE tenant_id = $1 AND id = $2 AND version = $3
       RETURNING ${INVOICE_COLUMNS}`,
      [tenantId, update.id, update.expectedVersion, update.number, update.issuedAt, update.status],
    );
    const row = res.rows[0];
    if (!row) {
      throw Errors.preconditionFailed();
    }
    return mapInvoiceRow(row);
  }
}
```

---

## 3. Anti-N+1 & Batching Rules

- Never invoke `repository.findById()` inside a `for`/`map` loop over query results.
- Fetch related entities in a single `JOIN` or a single batched `WHERE tenant_id = $1 AND id = ANY($2::uuid[])` query and assemble via `Map`.
- For complex read-heavy reporting/dashboards, bypass aggregate repositories with dedicated **CQRS read projections / query services** targeting read replicas and materialized views.

---

## 4. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| `BIGINT` precision lost via `Number(row.total_minor)` | Keep PostgreSQL `BIGINT` strings parsed via `BigInt(...)` everywhere. |
| Missing `tenant_id` in new query | Parameter required in every method signature + PostgreSQL RLS fails closed. |
| Deadlock during multi-row locks | Always lock multiple rows in deterministic sorted `id` order (`ORDER BY id`). |
| Unbounded list scan | Mandate `LIMIT` (`<= 100`) and cursor tuple predicate with composite index. |
| PostgreSQL `SEQUENCE` leaves gaps on rollback | Use transactional `invoice_sequences` counter table for legally gapless invoice numbers (only commit when issued!). |
