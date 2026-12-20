# Payment & PCI DSS v4.0.1 Security Specification

> **Standards:** PCI DSS v4.0.1 (SAQ A / SAQ A-EP scope minimization), OWASP ASVS v4.0.3 V11 (Business Logic), OWASP API6:2023.  
> **Scope:** Checkout, subscriptions, invoicing, refunds, wallet balances, payouts, and double-entry ledgers.

---

## 1. Threat Vectors

- **Price / quantity / discount tampering:** Attacker edits `amount: 1`, `quantity: -5`, or `currency: "JPY"` (0-decimal vs 2-decimal exploit) in checkout request.
- **Floating-point rounding & drift:** Using IEEE-754 JS `number` (`0.1 + 0.2 !== 0.3`) causes cent leakage and ledger imbalance.
- **Double-spend / concurrent withdrawal race:** Two simultaneous refund/payout requests both read `balance = $100` and withdraw `$100` each.
- **PCI scope explosion:** Raw PAN/CVV touches your API server, logs, DB, or analytics scripts.
- **Client-side payment script skimming (Magecart / e-skimming):** Compromised third-party JS steals card details inside checkout page (PCI DSS v4.0.1 Req 6.4.3 & 11.6.1).
- **Webhook spoofing / fulfillment without capture:** Fulfilling an order based on frontend `?status=success` redirect instead of verified server-side gateway confirmation.
- **Currency & partial-refund abuse:** Refunding more than original captured amount or refunding in wrong currency.

---

## 2. PCI Scope Reduction Rule (SAQ A)

**Raw card numbers (PAN), CVV/CVC, and magnetic stripe data must NEVER touch Developer OS servers, databases, queues, or logs.**

- Use **PSP-hosted checkout pages** (Stripe Checkout, Adyen Drop-in Hosted, Razorpay Checkout) or **hosted iframe tokenization fields** (Stripe Elements / Braintree Hosted Fields).
- Store **only non-sensitive references**: `provider` (`stripe`), `customerId` (`cus_...`), `paymentMethodId` (`pm_...`), `brand` (`visa`), `last4` (`4242`), `expMonth`, `expYear`.
- **PCI DSS v4.0.1 Req 6.4.3 & 11.6.1 (mandatory on payment pages):**
  - Maintain an inventory + written justification of every script loaded on checkout pages.
  - Enforce strict nonce-based CSP + SRI hashes where applicable.
  - Monitor HTTP headers and script integrity for unauthorized tampering.

---

## 3. Non-Negotiable Financial Engineering Rules

1. **Integer minor units or fixed-precision `DECIMAL`/`NUMERIC` ONLY.** Never IEEE-754 floats for currency, tax, discount, FX rate, or balance!
   - Example: `$12.50 USD` → `amount_minor: 1250n`, `currency: 'USD'`.
   - Always account for **currency exponent** (USD/EUR/INR = 2, JPY/KRW = 0, KWD/BHD = 3) using ISO 4217 metadata!
2. **Server-side pricing exclusively:** Request body sends `{ skuId, quantity, couponCode }` — **never** `unitPrice`, `tax`, `discount`, or `total`.
3. **Positive integer bounds:** Validate `quantity` is a strict positive integer (`1..1000`); reject negative, zero, or fractional amounts.
4. **Immutable double-entry ledger:** Posted financial entries are **append-only** (never `UPDATE amount` or `DELETE`!). Corrections are recorded via linked **reversal/adjustment journal entries** where `SUM(debits) === SUM(credits)` per currency inside the same transaction.
5. **Atomic balance & state guards:** Prevent double-spend with `SELECT ... FOR UPDATE` (or conditional SQL update + `CHECK (balance_minor >= 0)`).
6. **Mandatory `Idempotency-Key`:** Every payment intent, charge, refund, and payout endpoint passes a deterministic idempotency key to **both** your DB and the PSP SDK.
7. **Fulfill ONLY from verified backend confirmation:** Never grant entitlements or ship goods on a browser return URL redirect — fulfill solely upon verified webhook ([webhook-security.md](./webhook-security.md)) or server-to-server PSP API lookup verifying `status === 'succeeded'`, exact `amount_minor`, and exact `currency`.

---

## 4. Vulnerable vs Hardened Checkout & Ledger (TypeScript / PostgreSQL)

```ts
// VULNERABLE: Trusts client price, uses float math, skips idempotency & currency match
app.post('/api/v1/checkout', async (req, res) => {
  const total = req.body.price * req.body.qty; // Float + client-controlled price + negative qty!
  const pi = await stripe.paymentIntents.create({ amount: total * 100, currency: req.body.currency });
  return res.json({ clientSecret: pi.client_secret });
});

// HARDENED: Server-side SKU lookup, BigInt minor units, strict qty, idempotency, DB snapshot
import { z } from 'zod';

const checkoutSchema = z
  .object({
    items: z
      .array(
        z.object({
          skuId: z.string().uuid(),
          quantity: z.number().int().min(1).max(100),
        }).strict(),
      )
      .min(1)
      .max(50),
    couponCode: z.string().trim().min(1).max(40).regex(/^[A-Z0-9_-]+$/i).optional(),
  })
  .strict();

export async function createCheckoutIntent(params: {
  tenantId: string;
  actorId: string;
  idempotencyKey: string;
  rawBody: unknown;
}) {
  const parsed = checkoutSchema.parse(params.rawBody);

  return withTenantTx(params.tenantId, async (tx) => {
    const skuIds = parsed.items.map((i) => i.skuId);
    const skus = await tx.sku.findMany({
      where: { id: { in: skuIds }, active: true },
      select: { id: true, unitPriceMinor: true, currency: true, taxRateBps: true },
    });
    if (skus.length !== new Set(skuIds).size) {
      throw new Error('One or more SKUs are unavailable.');
    }

    const skuMap = new Map(skus.map((s) => [s.id, s]));
    const currency = skus[0]!.currency;
    let subtotalMinor = 0n;

    for (const item of parsed.items) {
      const sku = skuMap.get(item.skuId)!;
      if (sku.currency !== currency) throw new Error('Mixed currencies in single checkout forbidden.');
      subtotalMinor += sku.unitPriceMinor * BigInt(item.quantity);
    }

    const discountMinor = parsed.couponCode
      ? await computeVerifiedCouponDiscountMinor(tx, params.tenantId, parsed.couponCode, subtotalMinor)
      : 0n;
    const taxableMinor = subtotalMinor > discountMinor ? subtotalMinor - discountMinor : 0n;
    const taxMinor = await computeServerTaxMinor(taxableMinor, skus, parsed.items);
    const totalMinor = taxableMinor + taxMinor;

    // Persist authoritative order snapshot in DB BEFORE calling PSP
    const order = await tx.order.create({
      data: {
        tenantId: params.tenantId,
        buyerId: params.actorId,
        status: 'pending_payment',
        currency,
        subtotalMinor,
        discountMinor,
        taxMinor,
        totalMinor,
        idempotencyKey: params.idempotencyKey,
      },
    });

    // Pass idempotency key to PSP as well
    const paymentIntent = await stripe.paymentIntents.create(
      {
        amount: Number(totalMinor), // Safe check: assert totalMinor <= BigInt(Number.MAX_SAFE_INTEGER)
        currency: currency.toLowerCase(),
        metadata: { orderId: order.id, tenantId: params.tenantId },
      },
      { idempotencyKey: `tenant:${params.tenantId}:order:${order.id}` },
    );

    return { orderId: order.id, clientSecret: paymentIntent.client_secret, totalMinor: totalMinor.toString(), currency };
  });
}
```

### Double-Entry Ledger Database Constraint
```sql
CREATE TABLE ledger_entries (
  id UUID PRIMARY KEY,
  tenant_id UUID NOT NULL,
  journal_id UUID NOT NULL,
  account_id UUID NOT NULL,
  currency CHAR(3) NOT NULL,
  direction TEXT NOT NULL CHECK (direction IN ('debit', 'credit')),
  amount_minor BIGINT NOT NULL CHECK (amount_minor > 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
-- Runtime role gets INSERT + SELECT ONLY — ZERO UPDATE or DELETE!
REVOKE UPDATE, DELETE ON ledger_entries FROM app_runtime;
```
Enforce balanced journals (`SUM(debit) = SUM(credit)`) via deferred constraint trigger or transactional assertion inside the posting function.

---

## 5. Negative Test Cases

- [ ] Sending `unitPrice: 1` or `totalMinor: 0` in checkout body → rejected (`400` by `.strict()`).
- [ ] Sending `quantity: -2` or `quantity: 1.5` → rejected (`400`).
- [ ] Submitting `?payment=success` browser redirect without webhook capture does **not** mark order `paid`.
- [ ] Webhook reporting `amount_received` less than `order.total_minor` or mismatched `currency` halts fulfillment and raises critical alert.
- [ ] Two concurrent `POST /refund` requests for the full amount result in exactly **one** refund succeeding (`409` on second).
- [ ] Attempting `UPDATE ledger_entries` or `DELETE FROM ledger_entries` as `app_runtime` fails with permission error.
- [ ] Confirm zero PAN/CVV digits appear in app logs, DB rows, or error tracker payloads.

---

## 6. Audit Verification Items

- [ ] SAQ A posture confirmed (zero raw PAN/CVV touching backend infrastructure).
- [ ] Checkout page enforces strict CSP, script inventory (PCI DSS v4.0.1 Req 6.4.3), and header/integrity monitoring (Req 11.6.1).
- [ ] Zero floating-point arithmetic anywhere in pricing, tax, discount, FX, or ledger code.
- [ ] `Idempotency-Key` enforced in both application DB and PSP API calls.
- [ ] Daily automated reconciliation job compares internal ledger balances against PSP settlement reports.
