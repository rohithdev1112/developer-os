# Folder Structure Blueprint: Billing, Payments & Subscription Ledger

> **Scope:** Financial-grade billing platform (Plans, Subscriptions, Usage Metering, Invoicing, Tax, Double-Entry Ledger, Payment Gateway Adapters, Webhooks, Dunning, Refunds, Reconciliation).  
> **PCI Rule:** **Never** touch raw card PAN/CVV numbers in your backend or database — tokenize client-side via PCI-DSS Level 1 gateway elements (Stripe Elements / Adyen Drop-in).

---

## 1. Canonical Module Layout

```text
billing-platform/src/
├── bootstrap/
├── config/
├── shared/
│   ├── kernel/                               # TenantId, Money (bigint minor units), Currency, IdempotencyKey
│   ├── idempotency/                          # Request-hash idempotency store (unique tenant_id + key)
│   └── outbox/
└── modules/
    ├── catalog/                              # Products, versioned immutable Prices, Tiers, Coupons
    ├── subscriptions/                        # Trial -> Active -> PastDue -> Paused -> Canceled state machine
    ├── metering/                             # Idempotent usage event ingestion + rollup aggregation windows
    ├── invoicing/                            # Draft -> Finalized (immutable!) -> Paid -> Void / Credit Notes
    ├── tax/                                  # Tax calculation port (Avalara/Stripe Tax/internal rules ACL)
    ├── payments/                             # PaymentIntents, Refunds, Chargebacks, PaymentMethod tokens ONLY
    │   └── infrastructure/
    │       ├── gateways/stripe.adapter.ts    # Implements PaymentGatewayPort
    │       └── webhooks/stripe-webhook.ts    # Raw-body HMAC verification + event dedup inbox
    ├── ledger/                               # Immutable double-entry financial ledger (source of truth!)
    ├── dunning/                              # Smart retry schedules, grace periods, entitlement downgrade events
    ├── entitlements/                         # Read-fast plan feature/quota snapshot (always read Primary for gating!)
    └── reconciliation/                       # Daily gateway settlement vs internal ledger mismatch detector
```

---

## 2. Financial-Grade Non-Negotiable Rules

| Invariant | Implementation Requirement |
|---|---|
| **Zero Floats — Anywhere** | `Money` Value Object uses `bigint` minor units + uppercase ISO-4217 currency; DB uses `BIGINT` minor units (or `NUMERIC(19, 4)` for sub-cent metered unit rates, rounded explicitly using documented banker's/half-up rounding policy). |
| **Immutable Double-Entry Ledger** | Every charge, refund, tax, credit note, and payout posts balanced journal legs (`DR`/`CR` sum to `0`). Never overwrite a balance column directly without an accompanying immutable ledger entry. |
| **Webhook Inbox Deduplication** | 1. Verify raw-body HMAC signature + timestamp replay window (`<= 5 min`). 2. Insert `(provider, provider_event_id)` with `UNIQUE` constraint inside DB tx. 3. Ignore duplicates with `200 OK`. 4. Process state transition idempotently (handle **out-of-order** events by checking provider timestamp/version!). |
| **Mandatory Idempotency Keys** | Require `Idempotency-Key` on every charge, refund, invoice finalize, subscription create/change, and pass deterministic derived key to Stripe/Adyen API calls. |
| **Proration & Versioned Prices** | Never mutate an active `Price` record referenced by live subscriptions; create a new versioned `Price` and migrate deliberately. |
| **Server-Side Price Authority** | Checkout endpoints accept `{ priceId, quantity, couponCode }` ONLY — **never** trust client-supplied `amount`, `tax`, or `discount`. |
| **Daily Reconciliation Job** | Automated job compares gateway settlement/payout totals vs. internal ledger entries; pages finance/engineering on any `!= 0` variance. |
| **PCI DSS Scope Minimization** | Store **only** opaque gateway tokens (`cus_...`, `pm_...`), last 4 digits, brand, and expiry month/year. Never log raw webhook payloads containing billing PII unnecessarily. |

---

## 3. Verification Checklist

- [ ] Property-based tests (`fast-check`) prove invoice rounding/tax splits never lose or fabricate a cent (`sum(allocations) === total`).
- [ ] Double-entry ledger invariant test asserts zero imbalance across charges, partial refunds, chargebacks, and credits.
- [ ] Webhook handler tested against: invalid signature (`401`/`400`), stale timestamp, duplicate replay (`200` no-op), and out-of-order event arrival.
- [ ] Zero floating-point operators used on currency values across backend and frontend totals (server is authoritative).
- [ ] Reconciliation job alerts on any discrepancy between payment processor and internal ledger.
- [ ] Raw PAN/CVV impossible to persist anywhere in schemas or logs.
