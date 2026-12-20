# Event-Driven Architecture

Reference blueprint for asynchronous domain communication, reliable publishing (transactional outbox), idempotent consumption, Dead-Letter Queues (DLQs), and Saga workflows.

---

## 1. Transactional Outbox Pattern (Eliminating Dual Writes)

Never write to a database and publish directly to a message broker inside the same request handler—if the broker call fails after commit (or succeeds before rollback), state diverges silently.

```mermaid
sequenceDiagram
    participant API as Use Case (API)
    participant DB as PostgreSQL (Single Tx)
    participant Relay as Outbox Relay Worker
    participant Broker as Message Broker
    participant Consumer as Downstream Consumer

    API->>DB: BEGIN
    API->>DB: INSERT/UPDATE domain state (e.g. invoices)
    API->>DB: INSERT INTO outbox_events (event_id, payload, status='pending')
    API->>DB: COMMIT
    Relay->>DB: SELECT ... FOR UPDATE SKIP LOCKED (batch)
    Relay->>Broker: Publish event (messageId = event_id)
    Broker-->>Relay: Ack
    Relay->>DB: UPDATE outbox_events SET published_at = NOW()
    Broker->>Consumer: Deliver (at-least-once)
    Consumer->>DB: INSERT INTO processed_events (event_id, consumer_name) ON CONFLICT DO NOTHING
    Consumer->>DB: Execute side effect + COMMIT
```

### Canonical Outbox Table (PostgreSQL)

```sql
CREATE TABLE outbox_events (
    id              UUID PRIMARY KEY,
    tenant_id       UUID NOT NULL,
    aggregate_type  TEXT NOT NULL,
    aggregate_id    UUID NOT NULL,
    event_type      TEXT NOT NULL,
    schema_version  SMALLINT NOT NULL DEFAULT 1,
    payload         JSONB NOT NULL,
    traceparent     TEXT,
    occurred_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    published_at    TIMESTAMPTZ,
    attempts        SMALLINT NOT NULL DEFAULT 0,
    last_error      TEXT
);

CREATE INDEX idx_outbox_unpublished
    ON outbox_events (occurred_at)
    WHERE published_at IS NULL;
```

Use `FOR UPDATE SKIP LOCKED` so multiple relay instances scale horizontally without double-publishing normal batches.

---

## 2. Standard Event Envelope

Every domain event uses a strict versioned envelope—**never** publish raw ORM rows or PII/secrets unless explicitly encrypted and required:

```json
{
  "eventId": "0195f1b2-4e7a-7c3d-9e21-88a1c3f4d900",
  "eventType": "billing.invoice.issued",
  "schemaVersion": 1,
  "tenantId": "0195e0a0-1111-7000-8000-000000000001",
  "aggregateId": "0195f1b2-1234-7000-8000-000000000042",
  "occurredAt": "2026-04-12T10:15:30.123Z",
  "traceparent": "00-4bf92f3577b34da6a3ce929d0e0e4736-00f067aa0ba902b7-01",
  "data": {
    "invoiceNumber": "INV-2026-0042",
    "currency": "USD",
    "totalMinor": 125000
  }
}
```

**Thin vs Fat Events:** Prefer thin notification events carrying IDs and immutable snapshot facts (`totalMinor`, `currency`). Consumers fetch sensitive or mutable current state via authorized read APIs.

---

## 3. Idempotent Consumer Rules (At-Least-Once Delivery)

Assume **every** message can be delivered **twice**, **out of order**, or **hours late**.

1. **Inbox / Deduplication Table:** Record `(consumer_name, event_id)` inside the **exact same database transaction** as the consumer's state mutation (`PRIMARY KEY (consumer_name, event_id)`).
2. **Version / Timestamp Guard:** For state-sync projections, include `aggregate_version` and ignore events where `incoming.version <= current.version`.
3. **Tenant Context Restoration:** Restore `tenant_id` from the envelope (never default to global/admin context), set PostgreSQL RLS `app.tenant_id` locally inside the transaction (`SET LOCAL`), and validate permissions for automated system actions.
4. **No PII in Error Logs:** When moving a poison message to DLQ, log `eventId`, `eventType`, `tenantId`, error class, and attempt count—redact full payloads.

---

## 4. Retry, Backoff & DLQ Policy

| Error Class | Action |
|---|---|
| Transient infra (`503`, `429`, lock timeout, network reset) | Exponential backoff + jitter (`2s, 8s, 32s, 2m, 10m`) up to max 5–8 attempts |
| Permanent validation / schema mismatch / business conflict | Send immediately to DLQ; alert on-call; do not spin-retry |
| Missing dependency (out-of-order parent event) | Bounded delayed retry (e.g., 3 attempts over 5 min), then DLQ |

**DLQ Replay Checklist:**
- Fix root cause and verify idempotency first.
- Replay in throttled batches (e.g., 50 msg/s) to avoid thundering herds.
- Monitor consumer error rate, DB CPU, and external API rate-limit headers during replay.

---

## 5. Saga Pattern: Orchestration vs Choreography

| Approach | Best When | Watch Out For |
|---|---|---|
| **Choreography** (events trigger peers) | 2–3 loosely coupled steps (e.g., invoice issued → send email → update CRM metric) | Hidden cyclic flows and hard-to-trace business state beyond 4 steps |
| **Orchestration** (explicit state machine) | Critical multi-step workflows with compensations (e.g., order → reserve stock → charge card → emit shipping label) | Orchestrator must remain thin—coordinate states, don't absorb domain math |

Every non-reversible external step (payment charge, inventory shipment, tax filing) requires an explicit **compensating transaction** (refund, restock entry, credit note)—never delete historical records.

---

## 6. Related References

- [Billing & Double-Entry Ledger](./billing-ledger-architecture.md)
- [Microservices Boundaries](./microservices-boundaries.md)
- [Background Jobs](../.ai/backend/background-jobs.md)
- [Webhooks Security](../.ai/security/webhook-security.md)
