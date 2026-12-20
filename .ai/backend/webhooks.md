# Webhooks (Inbound Verification & Outbound Delivery) Standard

> **Scope:** Cryptographically verified inbound provider webhooks (Stripe, Razorpay, GitHub, Slack) and reliable outbound tenant webhook delivery with HMAC signatures, retries, and SSRF protection.  
> **Companion Specs:** [idempotency.md](./idempotency.md) · [queues.md](./queues.md) · [payments.md](./payments.md) · [validation.md](./validation.md)

---

## 1. Inbound Webhooks (Hardening Checklist)

1. **Preserve exact raw bytes.** Mount `express.raw({ type: 'application/json', limit: '2mb' })` **before** `express.json()` on webhook routes. Re-serializing parsed JSON alters whitespace/key order and breaks HMAC verification.
2. **Verify signature before parsing or side effects.**
   - Compute `HMAC-SHA256(secret, `${timestamp}.${rawBody}`)` (or provider SDK equivalent).
   - Compare digests using **`crypto.timingSafeEqual`** (guard identical byte length first). Never use `===`.
   - Enforce a strict **replay timestamp tolerance** (e.g., `±300 seconds`).
   - Support **dual active secrets** during rotation windows.
3. **Deduplicate durably in PostgreSQL.** Providers guarantee *at-least-once* delivery and retry on network blips. Insert `(provider, provider_event_id)` into `webhook_events` with a `UNIQUE` constraint **before** processing. If duplicate (`23505`), return `200 OK` immediately.
4. **Acknowledge fast (`< 500 ms`).** Verify signature → persist event row + enqueue job (or transactional outbox) → return `200 OK`. Execute heavy business logic, PDFs, or emails asynchronously inside workers.
5. **Reconcile out-of-order events.** Never assume `invoice.paid` arrives after `invoice.created`. Use event timestamps, monotonic sequence numbers, or fetch authoritative current state from the provider API when ambiguous.

```ts
import { createHmac, timingSafeEqual } from 'node:crypto';
import type { Request, RequestHandler } from 'express';
import { AppError } from '../errors/app-error.js';

export function verifyHmacWebhook(options: {
  secrets: readonly string[];
  signatureHeader: string;
  timestampHeader: string;
  toleranceSeconds?: number;
}): RequestHandler {
  const tolerance = options.toleranceSeconds ?? 300;

  return (req: Request, _res, next): void => {
    const rawBody = req.body;
    if (!Buffer.isBuffer(rawBody)) {
      next(
        new AppError({
          status: 400,
          code: 'WEBHOOK_RAW_BODY_MISSING',
          typeSlug: 'webhook-raw-body-missing',
          title: 'Invalid Webhook Payload',
          publicDetail: 'Webhook raw body was not preserved.',
        }),
      );
      return;
    }

    const sigHeader = req.get(options.signatureHeader);
    const tsHeader = req.get(options.timestampHeader);
    if (!sigHeader || !tsHeader || !/^\d+$/.test(tsHeader)) {
      next(unauthorizedWebhook('Missing or malformed signature headers.'));
      return;
    }

    const timestamp = Number(tsHeader);
    const ageSeconds = Math.abs(Math.floor(Date.now() / 1000) - timestamp);
    if (ageSeconds > tolerance) {
      next(unauthorizedWebhook('Webhook timestamp outside tolerance window.'));
      return;
    }

    const provided = Buffer.from(sigHeader, 'hex');
    const signedPayload = Buffer.concat([Buffer.from(`${tsHeader}.`, 'utf8'), rawBody]);

    const matched = options.secrets.some((secret) => {
      const expected = createHmac('sha256', secret).update(signedPayload).digest();
      return expected.length === provided.length && timingSafeEqual(expected, provided);
    });

    if (!matched) {
      next(unauthorizedWebhook('Invalid webhook signature.'));
      return;
    }

    next();
  };
}

function unauthorizedWebhook(detail: string): AppError {
  return new AppError({
    status: 401,
    code: 'WEBHOOK_SIGNATURE_INVALID',
    typeSlug: 'webhook-signature-invalid',
    title: 'Invalid Webhook Signature',
    publicDetail: detail,
  });
}
```

### Inbound Event Inbox Table
```sql
CREATE TABLE inbound_webhook_events (
  id                 UUID        PRIMARY KEY,
  provider           TEXT        NOT NULL,
  provider_event_id  TEXT        NOT NULL,
  event_type         TEXT        NOT NULL,
  payload            JSONB       NOT NULL,
  status             TEXT        NOT NULL CHECK (status IN ('pending', 'processed', 'failed', 'ignored')),
  attempts           SMALLINT    NOT NULL DEFAULT 0,
  last_error         TEXT,
  received_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  processed_at       TIMESTAMPTZ,
  UNIQUE (provider, provider_event_id)
);
```

---

## 2. Outbound Webhooks (Tenant-Configured Endpoints)

### Payload & Signature Headers
Emit signed, versioned envelopes with a deterministic `eventId`:
```http
POST https://customer.example/hooks/billing HTTP/1.1
Content-Type: application/json
User-Agent: PlatformWebhooks/1.0
X-Webhook-Id: evt_0195f2c48b2a7c1d9a4e
X-Webhook-Timestamp: 1766213583
X-Webhook-Signature: t=1766213583,v1=<hex-hmac-sha256>
X-Webhook-Event: invoice.issued
```
Payload includes `id`, `type`, `apiVersion`, `occurredAt`, `tenantId`, and `data` (never include raw PII/secrets if not explicitly subscribed).

### SSRF Defense (Mandatory Before Every Outbound Call)
Tenant-supplied webhook URLs are a classic SSRF vector targeting cloud metadata (`169.254.169.254`), Redis, or internal VPC services:
1. Allow **only `https:`** (port 443; disallow embedded credentials in URL).
2. Resolve DNS explicitly (`dns.lookup` with `all: true`), reject any IP in loopback (`127.0.0.0/8`, `::1`), RFC 1918 (`10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`), link-local (`169.254.0.0/16`, `fe80::/10`), multicast, carrier-grade NAT (`100.64.0.0/10`), or unspecified ranges.
3. **Pin the validated IP** in the custom `http.Agent` / `lookup` callback to defeat DNS rebinding (TOCTOU between check and connect).
4. **Disable HTTP redirects** (`redirect: 'manual'`, treat `3xx` as failure) so an attacker cannot bounce to `http://169.254.169.254/`.
5. Enforce hard connect + response timeouts (e.g., 5s connect, 10s total) and cap response body read (e.g., 16 KB for error logging only).

### Delivery, Retries & Circuit Breaker
- Publish events via the **transactional outbox** table inside the domain mutation transaction.
- Worker delivers with exponential backoff + jitter: `10s`, `1m`, `5m`, `30m`, `2h`, `6h`, `12h`, `24h` (~8 attempts over ~48h).
- Treat only `2xx` as delivered. Retry `408`, `429` (respect `Retry-After` up to cap), and `5xx` / timeouts. Pause immediately on persistent `410 Gone`.
- **Auto-disable circuit breaker:** If an endpoint fails consecutively for 72 hours (or > N attempts), mark `disabled`, stop retrying, and notify the tenant admin via email/in-app alert. Provide a UI button to replay failed deliveries.

---

## 3. Operational Failure Modes

| Failure Mode | Mitigation |
|---|---|
| `express.json()` breaks HMAC check | Mount `express.raw()` exclusively on webhook route before global JSON parser. |
| Duplicate provider delivery double-credits balance | `UNIQUE (provider, provider_event_id)` + atomic status update in DB. |
| SSRF / DNS rebinding via tenant webhook URL | Strict IP blocklist + pinned DNS lookup + disable redirects + egress firewall. |
| Slow customer endpoint starves worker pool | Strict 10s timeout + per-endpoint concurrency cap + dedicated outbound webhook queue. |
| Lost webhook during DB commit/publish gap | Transactional outbox table committed atomically with business state. |
