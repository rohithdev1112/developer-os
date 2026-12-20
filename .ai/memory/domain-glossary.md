# Memory: Domain Glossary (Canonical Ubiquitous Language)

> **Purpose:** Shared definitions across CRM, ERP, Billing/Ledger, SaaS, and Web/Mobile products. Use exact terms in code, schemas, APIs, events, and docs — never invent conflicting synonyms.

---

## 1. Platform & Multi-Tenancy

| Term | Canonical Definition | Avoid Ambiguous Synonyms |
|---|---|---|
| **Tenant** | Isolated customer organization owning its users, data, billing, and configuration (`tenant_id`). | `org`, `company`, `workspace`, `client` mixed interchangeably |
| **Actor / Principal** | Authenticated human user or service account performing an action (`actor_id`). | Mixing `user`, `member`, `caller` |
| **Role** | Named bundle of permissions scoped to a tenant or platform (`admin`, `accountant`, `sales_rep`). | `type`, `level`, `group` |
| **Permission** | Atomic capability string (`<domain>:<resource>:<action>`, e.g., `billing:invoice:void`). | `right`, `flag`, `access` |
| **Idempotency Key** | Client-generated unique key bounding retries of a mutating request to one logical execution. | `requestToken`, `dedup` |
| **Outbox Event** | Immutable event row written inside the same DB transaction as state change, published asynchronously. | `pendingHook` |

---

## 2. CRM Domain

| Term | Canonical Definition |
|---|---|
| **Lead** | Unqualified prospect captured from marketing/inbound/import before qualification. |
| **Account** | Qualified B2B organization (or household) representing an ongoing business relationship. |
| **Contact** | Individual person associated with one or more Accounts or Leads. |
| **Opportunity / Deal** | Tracked revenue pipeline record with stage, amount, currency, expected close date, and owner. |
| **Activity** | Immutable timeline entry (call, email, meeting, note, status change) tied to a Lead/Contact/Account/Deal. |

---

## 3. ERP & Inventory Domain

| Term | Canonical Definition |
|---|---|
| **SKU (Stock Keeping Unit)** | Unique sellable/trackable product variant within a tenant. |
| **Warehouse / Location** | Physical or virtual bin where inventory quantities are tracked. |
| **Stock Ledger Entry** | Append-only quantity movement (`+` receipt, `-` fulfillment, adjustment, transfer) deriving on-hand balance. |
| **Purchase Order (PO)** | Formal commitment sent to a Vendor to acquire goods/services. |
| **Sales Order (SO)** | Confirmed customer order reserving/allocating inventory prior to fulfillment and invoicing. |
| **Fulfillment / Shipment** | Physical dispatch reducing reserved/on-hand stock with carrier/tracking metadata. |

---

## 4. Billing, Invoicing & Accounting Ledger

| Term | Canonical Definition |
|---|---|
| **Quote / Estimate** | Non-posting price proposal valid until expiration; converts to SO or Draft Invoice. |
| **Invoice** | Legal payment demand. Lifecycle: `draft` → `posted`/`issued` → `partially_paid` / `paid` / `overdue` / `void`. Immutable once posted. |
| **Credit Note** | Immutable reversing document reducing an issued invoice balance (refunds, returns, billing errors). |
| **Payment** | Settled or pending monetary transfer captured via gateway or manual record, allocated across one or more invoices. |
| **Journal Entry** | Atomic, balanced (`SUM(debit) = SUM(credit)`) double-entry accounting posting tied to a source document. |
| **Ledger Account** | Chart-of-accounts bucket (`asset`, `liability`, `equity`, `revenue`, `expense`). |
| **Minor Units** | Smallest indivisible currency unit (`1050` cents = `$10.50` USD; note zero-decimal currencies like `JPY`). |
| **Basis Points (bps)** | 1/100th of 1% (`1800` bps = `18.00%` tax rate) to avoid floating-point rates. |
| **Reconciliation** | Deterministic matching of internal ledger/payment records against bank or gateway settlement reports. |
