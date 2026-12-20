# Idempotency Key & Exactly-Once Effect Standard

> **Scope:** Safe retry semantics for mutating HTTP APIs, billing/payment endpoints, provisioning, webhooks, and background consumers.  
> **Companion Specs:** [api-design.md](./api-design.md) · [payments.md](./payments.md) · [webhooks.md](./webhooks.md) · [database-integration.md](./database-integration.md)

---

## 1. Why Idempotency Is Mandatory

Networks drop responses after the server commits. Mobile clients retry automatically on timeout. Reverse proxies retry on connection reset. Without server-enforced idempotency, any non-idempotent `POST` can double-charge customers, issue duplicate invoices, or duplicate ledger postings.

**Mandatory on:**
- Payment charges, refunds, payouts, transfers.
- Invoice issuance, credit notes, journal entry posting.
- Order/subscription creation and cancellation.
- Tenant/account provisioning, invite emails, password-reset dispatches.
- External webhook receivers and queue consumers.

---

## 2. HTTP Protocol Contract

- Client sends `Idempotency-Key: <opaque-string>` (UUIDv4/v7 or 16–128 chars matching `/^[A-Za-z0-9._:-]{16,128}$/`).
- Return `428 Precondition Required` if missing on endpoints where idempotency is mandatory.
- Return `400 Bad Request` if malformed.
- Scope uniqueness strictly to `(tenant_id, actor_scope, http_method, route_template, idempotency_key)` so two tenants or endpoints can never collide or leak cached responses!
- Compute a canonical **SHA-256 request fingerprint** over method + route + normalized JSON body (sorted keys).
  - Same key + **different** fingerprint → `409 Conflict` (`IDEMPOTENCY_KEY_PAYLOAD_MISMATCH`).
  - Same key + currently `in_progress` (lock active) → `409 Conflict` (`IDEMPOTENCY_CONCURRENT_REQUEST`) with `Retry-After: 1` (never execute twice).
  - Same key + `completed` → replay stored `status_code`, safe response headers, and `response_body`, adding `Idempotency-Replayed: true`.

---

## 3. PostgreSQL Schema (Transactional Lock + Replay)

Do **not** rely solely on Redis for financial idempotency — Redis eviction, failover, or TTL loss causes double charges. Persist idempotency records in PostgreSQL inside the **same database transaction** as the domain mutation (atomic commit).

```sql
CREATE TABLE idempotency_keys (
  tenant_id           UUID         NOT NULL,
  scope_key           TEXT         NOT NULL,  -- e.g. 'POST:/api/v1/payments'
  idempotency_key     VARCHAR(128) NOT NULL,
  request_hash        BYTEA        NOT NULL,  -- SHA-256 of canonical request
  status              TEXT         NOT NULL CHECK (status IN ('in_progress', 'completed', 'failed_retryable')),
  locked_until        TIMESTAMPTZ  NOT NULL,
  response_status     SMALLINT,
  response_headers    JSONB,
  response_body       JSONB,
  created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
  updated_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
  expires_at          TIMESTAMPTZ  NOT NULL,  -- typically NOW() + INTERVAL '24 hours' (7 days for billing)
  PRIMARY KEY (tenant_id, scope_key, idempotency_key)
);

CREATE INDEX idx_idempotency_keys_expires_at ON idempotency_keys (expires_at);
```

### Recovery Rule
- For purely DB-local mutations: execute `INSERT ... ON CONFLICT DO NOTHING` + domain writes + `UPDATE status = 'completed'` inside **one** PostgreSQL transaction. Rollback automatically releases the key on failure!
- For mutations that call an **external provider** (e.g., Stripe):
  1. Commit Phase 1 row with `status = 'in_progress'` and `locked_until = NOW() + 60s`.
  2. Call external provider passing a deterministic derived provider key (`sha256(tenant_id + scope_key + idempotency_key)`).
  3. Commit Phase 2 updating `status = 'completed'` and storing response (or `failed_retryable` for transient 5xx/network errors so the client can safely retry with the same key).
  4. Never hold a PostgreSQL transaction open while waiting on an external HTTP call.

---

## 4. Reference Implementation (Strict TypeScript)

```ts
import { createHash } from 'node:crypto';
import type { Pool, PoolClient } from 'pg';
import { Errors } from '../errors/app-error.js';

export interface IdempotentResult<T> {
  readonly statusCode: number;
  readonly body: T;
  readonly headers?: Readonly<Record<string, string>>;
  readonly replayed: boolean;
}

export function hashCanonicalRequest(method: string, route: string, body: unknown): Buffer {
  const canonical = `${method.toUpperCase()}|${route}|${stableStringify(body)}`;
  return createHash('sha256').update(canonical).digest();
}

function stableStringify(value: unknown): string {
  if (value === null || typeof value !== 'object') return JSON.stringify(value);
  if (Array.isArray(value)) return `[${value.map(stableStringify).join(',')}]`;
  const entries = Object.entries(value as Record<string, unknown>)
    .filter(([, v]) => v !== undefined)
    .sort(([a], [b]) => a.localeCompare(b));
  return `{${entries.map(([k, v]) => `${JSON.stringify(k)}:${stableStringify(v)}`).join(',')}}`;
}

export async function runInDbIdempotency<T>(
  pool: Pool,
  params: {
    tenantId: string;
    scopeKey: string;
    key: string;
    requestHash: Buffer;
    ttlHours?: number;
  },
  work: (client: PoolClient) => Promise<{ statusCode: number; body: T; headers?: Record<string, string> }>,
): Promise<IdempotentResult<T>> {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    await client.query('SELECT set_config($1, $2, true)', ['app.tenant_id', params.tenantId]);

    const inserted = await client.query(
      `INSERT INTO idempotency_keys (tenant_id, scope_key, idempotency_key, request_hash, status, locked_until, expires_at)
       VALUES ($1, $2, $3, $4, 'in_progress', NOW() + INTERVAL '60 seconds', NOW() + ($5 || ' hours')::interval)
       ON CONFLICT (tenant_id, scope_key, idempotency_key) DO NOTHING
       RETURNING idempotency_key`,
      [params.tenantId, params.scopeKey, params.key, params.requestHash, String(params.ttlHours ?? 24)],
    );

    if (inserted.rowCount === 0) {
      const existing = await client.query<{
        request_hash: Buffer;
        status: string;
        response_status: number | null;
        response_headers: Record<string, string> | null;
        response_body: T | null;
      }>(
        `SELECT request_hash, status, response_status, response_headers, response_body
         FROM idempotency_keys
         WHERE tenant_id = $1 AND scope_key = $2 AND idempotency_key = $3
         FOR UPDATE`,
        [params.tenantId, params.scopeKey, params.key],
      );
      const row = existing.rows[0];
      if (!row) throw Errors.conflict('IDEMPOTENCY_STATE_ERROR', 'Conflict', 'Retry the request.');
      if (!row.request_hash.equals(params.requestHash)) {
        throw Errors.conflict(
          'IDEMPOTENCY_KEY_PAYLOAD_MISMATCH',
          'Idempotency Key Conflict',
          'This Idempotency-Key was already used with a different request payload.',
        );
      }
      if (row.status === 'completed' && row.response_status !== null) {
        await client.query('COMMIT');
        return {
          statusCode: row.response_status,
          body: row.response_body as T,
          headers: row.response_headers ?? undefined,
          replayed: true,
        };
      }
      throw Errors.conflict(
        'IDEMPOTENCY_CONCURRENT_REQUEST',
        'Request In Progress',
        'A request with this Idempotency-Key is currently being processed.',
      );
    }

    const result = await work(client);

    await client.query(
      `UPDATE idempotency_keys
       SET status = 'completed',
           response_status = $4,
           response_headers = $5::jsonb,
           response_body = $6::jsonb,
           updated_at = NOW()
       WHERE tenant_id = $1 AND scope_key = $2 AND idempotency_key = $3`,
      [
        params.tenantId,
        params.scopeKey,
        params.key,
        result.statusCode,
        JSON.stringify(result.headers ?? {}),
        JSON.stringify(result.body),
      ],
    );

    await client.query('COMMIT');
    return { ...result, replayed: false };
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
}
```

---

## 4. Storage, Retention & Security

- **Do not cache sensitive headers** (`Set-Cookie`, `Authorization`) or one-time secrets (plaintext API keys, recovery tokens) in `response_body` — return a safe mask or prohibit caching secrets with an explicit `redact` flag.
- **Retention:** 24h default; 7 days for financial/payment routes; clean up expired rows in batched background jobs (`DELETE ... WHERE ctid IN (SELECT ctid FROM idempotency_keys WHERE expires_at < NOW() LIMIT 5000)` or daily table partitions).
- **Natural-key DB defense:** Always pair idempotency keys with real `UNIQUE` constraints (e.g., `UNIQUE (tenant_id, provider, provider_event_id)` for webhooks, `UNIQUE (tenant_id, invoice_number)` for invoices) as defense-in-depth.

---

## 5. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Key collision across tenants | Include `tenant_id` in primary key + enforce PostgreSQL RLS. |
| Client retries with altered body | SHA-256 fingerprint mismatch returns `409`. |
| Server crashes mid Phase-2 external call | Worker reconciliation sweeper checks expired `in_progress` rows against provider API using the same deterministic provider idempotency key. |
| `500` error permanently cached | Roll back DB transaction (or mark `failed_retryable`), never cache transient `5xx`. |
| Replay returns stale huge payload | Enforce response size limit or store resource reference URI for large exports. |
