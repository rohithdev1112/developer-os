# Domain Blueprint: Billing, Invoicing & Ledger Software

> **Compliance Target:** PCI-DSS (tokenize cards via PSP — never store raw PAN/CVV), tax/audit immutability  
> **Arithmetic Standard:** Integer minor units (`BIGINT`) or `NUMERIC(19, 4)` + explicit rounding mode (`HALF_EVEN` / statutory rule)  
> **Core Schema:** Pair with `templates/database/double-entry-ledger-template.sql`

---

## 1. Core Bounded Contexts

- **Catalog & Pricing:** Products, plans, tiered/metered prices (versioned & immutable once referenced by active subscriptions).
- **Subscriptions & Entitlements:** Trial, active, past_due, paused, canceled states synchronized strictly from authoritative payment events.
- **Invoicing & Tax:** Draft -> finalized (immutable sequential number) -> paid / void / uncollectible; line-item snapshots preserve price, description, and tax rate at issue time.
- **Payments & Refunds:** Payment intents, idempotency keys, partial refunds, chargebacks, dunning schedule.
- **Double-Entry Ledger:** Every finalized invoice, payment, fee, tax liability, and refund posts a balanced journal entry (`SUM(debit) = SUM(credit)`).

---

## 2. Critical Security & Integrity Rules

- **Zero Client Trust:** Never accept `amount`, `tax`, `discount`, or `currency` from checkout client payloads — compute exclusively on the server from plan ID + quantity + validated coupon + tax service.
- **Webhook Verification:**
  1. Read raw unparsed request bytes.
  2. Verify provider HMAC signature using constant-time comparison (`crypto.timingSafeEqual` / `hash_equals`).
  3. Reject stale timestamps outside tolerance window (e.g., 5 minutes).
  4. Insert `provider_event_id` into unique `processed_webhook_events` table inside the same DB transaction to guarantee exactly-once processing.
- **Idempotency:** Require `Idempotency-Key` on every payment/invoice/refund creation endpoint; return the stored original response on duplicate keys.
- **PCI Scope Minimization:** Card fields live inside PSP-hosted Elements/Checkout iframe only.

---

## 3. Invoice Finalization & Reversal Flow

1. Draft invoice computes line subtotals, discounts, and tax using integer minor units (test rounding edge cases explicitly).
2. Finalize inside one DB transaction: assign sequential invoice number, lock invoice fields, post Accounts Receivable debit / Revenue & Tax Payable credit journal entry, enqueue PDF render via outbox.
3. Payment captured webhook: post Cash/Clearing debit / Accounts Receivable credit + PSP fee expense entry.
4. Correction after finalization: issue **Credit Note** referencing original invoice + balanced reversing ledger entry.

---

## 4. Verification Suite (Mandatory Before Launch)

- Property tests proving zero penny drift across split discounts, multi-line tax, and partial refunds.
- Replay test sending identical webhook event 10x concurrently -> exactly 1 ledger entry posted.
- Cross-tenant authorization test proving Tenant A cannot fetch Tenant B's invoice or PDF signed URL.
- Reconciliation job comparing PSP settlement totals against internal ledger balances daily (alert on `!= 0` variance).
