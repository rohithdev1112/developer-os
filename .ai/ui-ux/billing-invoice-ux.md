# Billing, Invoice & Financial UX Specification

> **Scope:** Trust-critical UX for invoices, checkout, subscriptions, tax breakdowns, credit notes, refunds, double-entry ledger views, and dunning flows.  
> **Companion:** [typography.md](./typography.md) · [data-tables-grids.md](./data-tables-grids.md) · [forms-ux.md](./forms-ux.md)

---

## 1. Non-Negotiable Financial Display Principles (`MUST`)

1. **Zero floating-point display drift.** Receive and format amounts from integer minor units (e.g., cents) or fixed-precision decimal strings (`"1234.50"`). Format with `Intl.NumberFormat(locale, { style: 'currency', currency: isoCode })`. Never perform tax/subtotal rounding in JavaScript floats on the client without matching authoritative server-computed totals.
2. **Explicit currency everywhere.** Always show currency symbol/ISO code — especially in multi-currency SaaS (`USD 1,250.00` vs `CAD 1,250.00`, never ambiguous `$1,250.00` when currencies mix in one table).
3. **Tabular right-aligned alignment.** Every monetary column uses `tabular-nums lining-nums` and `text-align: end`, keeping decimal points vertically aligned down the column.
4. **Immutable audit clarity.** Posted invoices and ledger entries visually communicate immutability (`Finalized — read-only`). Corrections happen via linked **Credit Notes**, **Debit Notes**, or **Void + Reissue** — never silent edits overwriting posted history.

---

## 2. Invoice Document & Detail Anatomy

Both web view and print/PDF view (`@media print` tested!) must share clear visual hierarchy:

```text
┌───────────────────────────────────────────────────────────────────┐
│ [Issuer Logo & Legal Name]              INVOICE   INV-2026-00421  │
│ Legal Address · Tax/VAT ID              Status: [● Open · Due 14d]│
├─────────────────────────────┬─────────────────────────────────────┤
│ Bill To:                    │ Issue Date:   2026-11-01            │
│ Client Legal Name           │ Due Date:     2026-12-01 (Net 30)   │
│ Address · VAT/GST ID        │ Currency:     USD                   │
│ PO Number: PO-88412         │ Terms / Ref:  Contract #MSA-2026-09 │
├─────────────────────────────┴─────────────────────────────────────┤
│ Description                Qty   Unit Price    Tax       Amount   │
│ Platform Pro (Nov 2026)     10     $49.00     10%       $490.00   │
│ Dedicated SSO Add-on         1    $150.00     10%       $150.00   │
├───────────────────────────────────────────────────────────────────┤
│                                       Subtotal:         $640.00   │
│                                       Discount (10%):   -$64.00   │
│                                       Tax (10% VAT):     $57.60   │
│                                       ─────────────────────────   │
│                                       Total:            $633.60   │
│                                       Amount Paid:     -$200.00   │
│                                       Amount Due:       $433.60   │
├───────────────────────────────────────────────────────────────────┤
│ Payment Instructions / History · Download PDF · Pay Now           │
└───────────────────────────────────────────────────────────────────┘
```

- **Line-item editor (draft invoices):** Inline keyboard-navigable rows (`Tab` moves across Description → Qty → Unit Price → Tax Rate → `+ Add line`), instant server-previewed or decimal-safe live subtotal, clear drag handle + keyboard reorder, and undoable delete.
- **Tax transparency:** Break out each tax rate/jurisdiction on its own summary line (e.g., `GST 5%`, `QST 9.975%`), indicate tax-inclusive vs tax-exclusive pricing explicitly, and display reverse-charge notes when applicable.
- **Discount clarity:** Distinguish line-level vs invoice-level discounts, percentage vs fixed amount, and show resulting negative adjustment explicitly (`-$64.00`) rather than silently lowering unit price.

---

## 3. Invoice & Subscription Status Lifecycle

Always pair status badge (color + icon + text) with permitted next actions:

| Status | Visual Tone | Primary Actions |
|---|---|---|
| `Draft` | Neutral/Info | Edit, Preview PDF, Delete Draft, **Issue / Send** |
| `Open` / `Sent` | Info | Record Payment, Copy Payment Link, Send Reminder, Void / Issue Credit Note |
| `Partially Paid` | Warning | Record Remaining Payment, View Payment Allocations, Issue Credit Note |
| `Overdue` | Danger | Send Dunning Reminder, Record Payment, Escalate, Write Off (permissioned) |
| `Paid` | Success | Download Receipt/PDF, Issue Refund / Credit Note |
| `Void` | Neutral (muted strikethrough ref) | View Audit Reason, Duplicate as New Draft |
| `Uncollectible` | Neutral/Danger | View Write-off Entry, Reverse Write-off (Admin) |

Show a compact **balance progression indicator** when partially paid (`$200.00 paid of $633.60 — $433.60 remaining`).

---

## 4. Payment, Checkout & Idempotent Mutation UX

- **Order/payment summary stays visible** alongside the payment form on desktop (collapsible summary drawer on mobile).
- **Exact final amount on Pay button:** e.g., `Pay USD 433.60` (never vague `Submit` or `Confirm`).
- **In-flight protection:** Disable button immediately, show spinner + `Processing payment...`, instruct user not to refresh, attach client-generated `Idempotency-Key`, and handle slow webhook confirmation gracefully (`Payment received — confirming with bank...`).
- **3DS / SCA / Bank Redirects:** Preserve checkout state across redirect return URLs and query authoritative server payment status (never trust `?status=success` URL param alone!).
- **Actionable failure recovery:** Translate gateway decline codes into clear human guidance (`Your card was declined for insufficient funds. Try another card or contact your bank.`), keep entered non-sensitive fields intact, and never echo raw card PAN/CVV.
- **Trust cues without clutter:** Clear billing frequency (`$49/seat/month, billed annually at $588/seat`), renewal date, cancellation policy, and tax calculation notice *before* final charge.

---

## 5. High-Stakes Destructive Financial Actions

Actions like **Void Invoice**, **Issue Refund**, **Cancel Subscription**, **Write Off Bad Debt**, or **Delete Payment Method** require an `AlertDialog` stating:
1. Exact entity & amount (`Refund USD 150.00 on INV-2026-00421 to Visa •••• 4242`).
2. Whether the action is **irreversible** and downstream effects (e.g., *Stripe processing fees may not be returned; linked credit note CN-2026-0018 will be generated*).
3. Required reason dropdown/note for audit logs (`Customer requested`, `Duplicate charge`, `Service credit`).
4. Safe default focus on `Cancel`; distinct `danger` confirm button with explicit verb (`Issue refund`, not `Yes` or `OK`).

---

## 6. Dunning & Failed Payment UX

- In-app banner for past-due subscriptions stays factual, calm, and actionable (never scaremongering): state exact grace-period date before service interruption + single primary CTA (`Update payment method`).
- Show automatic retry schedule transparently (`Next automatic retry: Nov 18, 2026`).
- Distinguish `Billing Admin` (sees card update CTA) from `Standard Member` (sees `"Contact your workspace billing admin"`).

---

## 7. Print & Ledger Verification Checklist

- [ ] `@media print` hides nav chrome/buttons, preserves crisp dark-on-white contrast, repeats table headers across page breaks, prevents splitting summary block (`break-inside: avoid`).
- [ ] Zero floating-point calculations in UI totals; mixed currencies labeled with explicit ISO codes.
- [ ] `tabular-nums` right alignment applied to every price, tax, qty, and balance column.
- [ ] All destructive actions use `AlertDialog` with entity ID, amount, reason, and irreversibility notice.
- [ ] Double-click protection + `Idempotency-Key` wired on payment, refund, and invoice-issue actions.
- [ ] Checkout return handler re-fetches verified server status rather than trusting URL query flags.
