# Billing, PCI DSS & Tax Integrity Checklist

Mandatory pre-launch and pre-release gate for **any** payment, subscription, invoicing, refund, wallet, or accounting ledger change.

> Reference: [ADR-0003](../architecture/adr/0003-decimal-money-and-double-entry.md) · [Billing & Ledger Architecture](../architecture/billing-ledger-architecture.md).

---

## Money Math & Double-Entry Ledger `[BLOCKER]`

- [ ] Zero IEEE-754 floats anywhere in billing, tax, discount, FX, or ledger code (`BIGINT` minor units, `NUMERIC`, `BigInt`, `decimal.js`, or PHP `brick/math`).
- [ ] Currency exponent handled explicitly per ISO-4217 (JPY=0, USD/EUR/INR=2, KWD/BHD=3).
- [ ] Rounding mode documented and tested; split remainders allocated so `SUM(line_items) === invoice_total` to the exact minor unit.
- [ ] Every posted financial event writes a balanced double-entry journal entry (`SUM(debits) = SUM(credits)` per currency) verified by a **deferred DB constraint trigger** at `COMMIT`.
- [ ] Runtime DB role has `UPDATE`/`DELETE` **revoked** on `journal_entries`, `journal_lines`, and posted invoices. Corrections use reversing entries / credit notes (`reverses_id`).
- [ ] Server resolves authoritative SKU prices, discounts, coupons, and taxes—never trusts client-supplied amounts or totals.

## Payments, Idempotency & Webhooks `[BLOCKER]`

- [ ] Outbound PSP charge/refund/payout calls include deterministic `Idempotency-Key` scoped to `(tenant_id, invoice/order, attempt)`.
- [ ] Mutating billing endpoints require `Idempotency-Key` header with payload hash mismatch detection.
- [ ] Inbound webhooks verify **raw-body** HMAC signature via constant-time compare + timestamp replay window (`<= 5 min`).
- [ ] Duplicate webhook deliveries deduplicated via DB `UNIQUE (provider, provider_event_id)` inside the processing transaction.
- [ ] Invoice/order settlement is driven solely by verified webhooks or server-side PSP capture checks—**never** by client redirect success pages.
- [ ] Concurrency test confirms parallel payment/refund/wallet-debit requests cannot double-spend or over-refund.

## PCI DSS Scope & Security `[BLOCKER]`

- [ ] Hosted PSP fields/Elements/Checkout used so raw PAN, full track data, and CVV **never** touch app servers, DB, logs, or analytics (SAQ A target).
- [ ] PSP secret keys stored strictly in vault/env, separate test vs live keys, restricted IAM scope, zero client bundle exposure.
- [ ] Sensitive billing actions (bank account change, refund > threshold, payout edit, manual credit note) require MFA/step-up auth + audit log + notification.

## Tax, E-Invoicing & Reconciliation `[HIGH]`

- [ ] Finalized invoices snapshot immutable seller/buyer tax IDs (GSTIN/VAT), place of supply, tax codes, rates, exemption reasons, and per-line tax breakdown.
- [ ] Sequential legal invoice numbering enforced with gap-free transaction-locked counter where jurisdiction requires.
- [ ] Credit notes reference original finalized invoice number and reverse proportional tax accurately.
- [ ] Automated daily **3-way reconciliation** compares Internal Ledger ↔ PSP Settlement Report ↔ Bank Payout Feed, alerting on any variance `> 0` minor units.
- [ ] Dunning, failed-payment retries, grace periods, proration edge cases, and subscription cancellation terms verified against product/legal policy.
