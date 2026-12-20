# Webhook Security Specification (Inbound & Outbound)

> **Standards:** OWASP A08:2021 (Integrity), OWASP A10:2021 (SSRF), ASVS v4.0.3 V5.2.6 & V6.2.  
> **Scope:** Receiving webhooks (Stripe, Razorpay, GitHub, Twilio, Slack, partner events) and delivering outbound customer webhooks.

---

## 1. Threat Vectors

### Inbound Webhooks
- **Forged events:** Attacker sends fake `payment_intent.succeeded` directly to `/webhooks/stripe`.
- **Replay attacks:** Attacker captures a legitimate signed webhook and replays it later to trigger duplicate credits/fulfillment.
- **Timing side-channel:** Comparing HMAC hex strings with `===` instead of constant-time `timingSafeEqual`.
- **Re-serialized body mismatch:** Parsing JSON middleware first destroys raw byte whitespace/ordering, causing brittle hacks or skipped signature checks.
- **Race conditions / duplicate delivery:** Providers guarantee *at-least-once* delivery; non-idempotent handlers double-credit wallets.

### Outbound Webhooks (Customer-Configured URLs)
- **SSRF:** Customer registers `http://169.254.169.254/...` or `http://127.0.0.1:6379/` as their webhook endpoint.
- **Redirect pivot:** Public URL returns `302` to an internal IP.
- **Slow-tarpit worker exhaustion:** Customer endpoint hangs 60s per delivery, starving worker queues.

---

## 2. Inbound Webhook Hard Rules

1. **Mount raw body parser BEFORE `express.json()`** for webhook routes (`express.raw({ type: 'application/json', limit: '1mb' })`).
2. **Verify cryptographic signature (HMAC-SHA256 / Ed25519)** over the **exact raw bytes** using provider SDK or `crypto.timingSafeEqual` — **fail closed** on any error.
3. **Include & enforce timestamp tolerance:** Reject signatures older than **`300 seconds` (5 min)** (or future skew > 300s) to block replay attacks.
4. **Support dual-secret rotation:** Verify against `[currentSecret, previousSecret]` during rotation grace window.
5. **Deduplicate atomically by provider `event.id`:** Insert into `webhook_events(provider, event_id)` with a `UNIQUE (provider, event_id)` constraint before performing side effects.
6. **Acknowledge fast (`200 OK`) & process asynchronously:** Verify signature + persist event row atomically → enqueue background job → return `200`. Never run slow business logic inline risking provider timeout retries.
7. **Re-fetch / verify critical state when appropriate:** For high-value financial transitions, treat webhook as a wake-up signal or verify amount, currency, and expected order status match your server DB record before fulfilling.

---

## 3. Hardened Inbound Verifier (TypeScript / Express)

```ts
import express from 'express';
import { createHmac, timingSafeEqual } from 'node:crypto';

const MAX_TOLERANCE_SECONDS = 300; // 5 minutes

export function verifyHmacWebhook(params: {
  rawBody: Buffer;
  timestampHeader: string;
  signatureHeader: string; // e.g., hex digest of HMAC-SHA256(`${timestamp}.${rawBody}`)
  secrets: readonly string[]; // [current, optionalPrevious]
}): boolean {
  const ts = Number(params.timestampHeader);
  if (!Number.isInteger(ts)) return false;

  const nowSec = Math.floor(Date.now() / 1000);
  if (Math.abs(nowSec - ts) > MAX_TOLERANCE_SECONDS) return false;

  const provided = Buffer.from(params.signatureHeader, 'hex');
  if (provided.length !== 32) return false; // SHA-256 digest is strictly 32 bytes

  const signedPayload = Buffer.concat([
    Buffer.from(`${ts}.`, 'utf8'),
    params.rawBody,
  ]);

  // Verify against all active secrets without early-return branching leakage
  let matched = false;
  for (const secret of params.secrets) {
    const expected = createHmac('sha256', secret).update(signedPayload).digest();
    if (expected.length === provided.length && timingSafeEqual(expected, provided)) {
      matched = true;
    }
  }
  return matched;
}

// Mount BEFORE global express.json()!
export const webhookRouter = express.Router();

webhookRouter.post(
  '/webhooks/partner',
  express.raw({ type: 'application/json', limit: '1mb' }),
  async (req, res) => {
    const rawBody = req.body as Buffer;
    const ts = req.get('x-webhook-timestamp') ?? '';
    const sig = req.get('x-webhook-signature') ?? '';

    const secrets = [
      process.env.PARTNER_WEBHOOK_SECRET!,
      process.env.PARTNER_WEBHOOK_SECRET_PREV,
    ].filter((s): s is string => Boolean(s));

    if (!Buffer.isBuffer(rawBody) || !verifyHmacWebhook({ rawBody, timestampHeader: ts, signatureHeader: sig, secrets })) {
      req.log?.warn({ ip: req.ip, event: 'webhook.signature.failed' }, 'Invalid webhook signature');
      return res.status(401).json({ error: 'Invalid signature' });
    }

    const event = webhookEventSchema.parse(JSON.parse(rawBody.toString('utf8')));

    // Atomic idempotency insert — duplicate event_id is safely ACKed with 200 and skipped
    const inserted = await db.$executeRaw`
      INSERT INTO webhook_events (provider, event_id, event_type, received_at)
      VALUES ('partner', ${event.id}, ${event.type}, now())
      ON CONFLICT (provider, event_id) DO NOTHING
    `;

    if (inserted === 1) {
      await webhookQueue.enqueue({ provider: 'partner', eventId: event.id, payload: event });
    }

    return res.status(200).json({ received: true });
  },
);
```

---

## 4. Outbound Webhook Delivery Rules

When **your** platform sends webhooks to customer URLs:
1. **Sign every outbound delivery** with per-endpoint CSPRNG secret (`whsec_...`):
   - `X-Webhook-Id: evt_<uuid>`
   - `X-Webhook-Timestamp: <unix_seconds>`
   - `X-Webhook-Signature: t=<unix_seconds>,v1=<hex_hmac_sha256>`
2. **Validate target URL with [ssrf.md](./ssrf.md) fetcher** — HTTPS-only, port 443, public IPs only (IP pinned), **`redirect: 'manual'` (no following redirects)**, `5s` timeout, max response body read `4 KB`.
3. **Encrypt endpoint signing secrets at rest** using AES-256-GCM ([cryptography.md](./cryptography.md)).
4. **Never leak internal stack traces or sensitive PII** in outbound webhook payloads — send minimal scoped DTOs.
5. **Bounded retries with exponential backoff + jitter** (e.g., 1m, 5m, 30m, 2h, 12h, then auto-disable endpoint & notify tenant admin).

---

## 5. Negative Test Cases

- [ ] Flipping 1 character in raw body (even adding a trailing space) returns `401`.
- [ ] Replaying a validly signed webhook with timestamp 6 minutes old returns `401`.
- [ ] Sending the exact same valid event twice concurrently produces **one** DB row and **one** queued job.
- [ ] Missing signature header or empty secret returns `401` (fail closed).
- [ ] Outbound webhook targeting `https://127.0.0.1/hook`, `http://169.254.169.254/`, or a `302` redirect to private IP is blocked.
- [ ] Customer signing secret rotated cleanly: both old and new secrets verify during grace window; old fails once removed.

---

## 6. Audit Verification Items

- [ ] Webhook routes excluded from browser CSRF **only** because raw-body HMAC verification is enforced strictly.
- [ ] Global `express.json()` does not pre-consume webhook route bodies.
- [ ] `webhook.signature.failed` events logged and alerted on spikes.
- [ ] Outbound webhook worker runs in an SSRF-isolated egress network without cloud IAM metadata access.
