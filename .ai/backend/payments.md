# Payments & Financial Backend Integration Standard

> **Scope:** Card/ACH/UPI payment gateway integration (Stripe, Razorpay, Adyen), PCI DSS scope reduction, idempotency, refunds, disputes, and ledger reconciliation.  
> **Companion Specs:** [idempotency.md](./idempotency.md) · [webhooks.md](./webhooks.md) · [../domains/billing.md](../domains/billing.md)

---

## 1. Non-Negotiable Financial & PCI Rules

1. **Zero raw card data on our servers (PCI SAQ-A).** Use provider-hosted checkout or tokenized SDK Elements (Stripe Elements / Checkout, Razorpay Checkout). Never receive, log, store, or transmit PAN, CVV/CVC, or magnetic stripe data.
2. **Integer minor units only.** Store and calculate amounts using `BIGINT` minor units (cents/paise) + ISO-4217 currency code. For high-precision unit rates, FX ratios, or tax splits, use PostgreSQL `NUMERIC(20, 6)` or exact integer/bigint rational math — **never** JS `number` floats for currency (`0.1 + 0.2 !== 0.3`).
3. **Never trust client-supplied prices, discounts, or totals.** Clients send `planId`/`productId`, `quantity`, and optional `couponCode`; the server queries authoritative DB pricing and computes subtotal, discount, tax, and total.
4. **Never grant entitlements from frontend redirect callbacks.** Redirect URLs (`/checkout/success?session_id=...`) are untrusted. Grant access **only** after verifying a signed provider webhook (`payment_intent.succeeded` / `checkout.session.completed`) OR server-to-server provider API verification.
5. **Every payment action is idempotent and ledger-recorded.** Always pair external gateway mutations with both a PostgreSQL `idempotency_keys` record and a balanced double-entry ledger posting (see [billing.md](../domains/billing.md)).

---

## 2. Payment State Machine & Two-Phase Execution

Never hold a PostgreSQL transaction open across an external payment gateway HTTP call.

```text
created → pending_provider → requires_action (3DS/OTP) → authorized → captured → succeeded
                         ↘ failed / canceled
succeeded → partially_refunded → refunded
succeeded → disputed (chargeback) → dispute_won | dispute_lost
```

### Safe Charge Flow
1. **Phase 1 (DB Tx):** Validate order/invoice ownership (`tenant_id`), lock invoice row (`FOR UPDATE`), verify payable balance `> 0`, compute authoritative amount, insert `payment_attempts` row (`status = 'pending_provider'`, `provider_idempotency_key = sha256(...)`), commit.
2. **Phase 2 (External Call — No DB Tx Open):** Call gateway API (`stripe.paymentIntents.create(..., { idempotencyKey })`) with bounded timeout (15s).
3. **Phase 3 (DB Tx):** Persist `provider_payment_id`, update status, or handle transient network error by leaving `pending_provider` for webhook + reconciliation sweeper.
4. **Settlement (Verified Webhook):** On `payment_intent.succeeded` (deduplicated via `inbound_webhook_events`), atomically mark payment `succeeded`, allocate to invoice, record immutable double-entry ledger journal (`DR Cash/Clearing`, `CR Accounts Receivable`), and write transactional outbox event (`payment.succeeded`) to unlock fulfillment/receipt email.

---

## 3. Exact Currency & Tax Allocation (Zero Rounding Drift)

When splitting an invoice total or discount across `N` line items or installments, use the **largest-remainder method** so `sum(allocated_parts) === total_minor` to the exact cent:

```ts
export function allocateMinorUnits(totalMinor: bigint, weights: readonly bigint[]): bigint[] {
  if (weights.length === 0) throw new Error('Weights cannot be empty');
  const weightSum = weights.reduce((acc, w) => acc + w, 0n);
  if (weightSum <= 0n) throw new Error('Weight sum must be positive');

  const shares = weights.map((w, index) => {
    const numerator = totalMinor * w;
    return { index, base: numerator / weightSum, remainder: numerator % weightSum };
  });

  let remaining = totalMinor - shares.reduce((acc, s) => acc + s.base, 0n);
  const byRemainder = [...shares].sort((a, b) => (b.remainder > a.remainder ? 1 : b.remainder < a.remainder ? -1 : a.index - b.index));

  for (let i = 0; i < byRemainder.length && remaining > 0n; i++) {
    const target = byRemainder[i];
    if (target) {
      target.base += 1n;
      remaining -= 1n;
    }
  }

  return shares.map((s) => s.base);
}
```

Handle zero-decimal currencies (JPY, KRW) and three-decimal currencies (BHD, KWD, OMR) via an explicit ISO-4217 exponent table — never hardcode `* 100`.

---

## 4. Refunds, Disputes & Reconciliation

- **Refunds:** Require explicit permission (`payment:refund`) + step-up/audit reason. Lock payment row, verify `amount_minor <= captured_minor - refunded_minor`, pass deterministic idempotency key to gateway, post reversing ledger entries (never mutate or delete the original charge row).
- **Disputes / Chargebacks:** Automatically capture evidence metadata, alert finance/ops, freeze disputed credit/entitlement per policy, post fee + holdback ledger entries.
- **Daily Reconciliation Job (Mandatory):** Pull gateway settlement/balance-transaction reports daily and diff against internal ledger records. Page finance/on-call immediately on **any** unmatched payment, duplicate capture, amount mismatch, or stuck `pending_provider > 1h`.

---

## 5. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Double charge on timeout/retry | Deterministic derived `idempotencyKey` passed to gateway + Phase 1 DB record. |
| Frontend redirect spoofs payment success | Fulfill strictly via verified HMAC webhook or server-side gateway lookup. |
| Over-refund under concurrent requests | `SELECT ... FOR UPDATE` on payment row + DB `CHECK (refunded_minor <= captured_minor)`. |
| Webhook arrives before Phase 3 finishes | Webhook handler handles missing/pending local row gracefully (upsert or retryable nak). |
| Currency rounding leak across line items | Largest-remainder bigint allocation + explicit ISO-4217 minor-unit exponent map. |
| Sandbox key accidentally used in prod | Boot-time config assertion checking `sk_live_` prefix when `NODE_ENV === 'production'`. |
