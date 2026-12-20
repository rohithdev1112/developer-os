# Naming Conventions Standard

> **Scope:** Cross-stack, deterministic naming rules for files, code symbols, APIs, database objects, events, caches, env vars, and metrics.  
> **Core Rule:** Name for **domain meaning and role**, never for storage type, vague buckets (`data`, `item`, `temp`, `manager`), or Hungarian notation.

---

## 1. Code Symbols Matrix (TypeScript / JavaScript & PHP 8.3+)

| Artifact | TypeScript / JS | PHP 8.3+ | Example |
|---|---|---|---|
| **Classes / Interfaces / Types** | `PascalCase` (no `I` prefix!) | `PascalCase` (no `I` prefix or `Interface` suffix unless disambiguating concrete class) | `InvoiceRepository`, `PaymentGatewayPort` |
| **Functions / Methods** | `camelCase` (verb-first) | `camelCase` (verb-first) | `issueInvoice()`, `calculateTaxMinorUnits()` |
| **Variables / Properties** | `camelCase` | `camelCase` | `tenantId`, `dueAt` |
| **Booleans** | Prefix `is`/`has`/`can`/`should` | Prefix `is`/`has`/`can`/`should` | `isOverdue`, `canVoid`, `hasActiveSubscription` |
| **True Constants** | `SCREAMING_SNAKE_CASE` | `SCREAMING_SNAKE_CASE` | `MAX_PAGE_LIMIT = 100` |
| **Enums / Union Discriminants** | `PascalCase` name, `snake_case` wire values | Backed Enum `PascalCase`, cases `PascalCase`, values `snake_case` | `InvoiceStatus = 'partially_paid'` |
| **Generic Type Parameters** | Descriptive `T` prefix | N/A (PHPDoc `@template TEntity`) | `TCommand`, `TResult`, `TEntity` |
| **React Components / Hooks** | Component `PascalCase`, Hook `useCamelCase` | N/A | `InvoiceSummaryCard`, `useTenantPermissions` |
| **Private Fields** | `private readonly` / `#field` (no `_` prefix) | `private readonly` (no `_` prefix) | `private readonly clock: ClockPort` |

---

## 2. File & Directory Naming Matrix

| Ecosystem / Artifact | Convention | Example |
|---|---|---|
| **TypeScript / Node / Next.js / RN files** | `kebab-case` with role suffix | `issue-invoice.handler.ts`, `invoice.entity.ts`, `money.vo.ts`, `prisma-invoice.repository.ts` |
| **React Component files** | `PascalCase.tsx` OR `kebab-case.tsx` (be 100% consistent per repo; prefer `kebab-case` on Linux/Windows portability) | `invoice-table.tsx` or `InvoiceTable.tsx` |
| **Test files** | `<source>.test.ts` (unit), `<source>.integration.test.ts`, `<flow>.spec.ts` (E2E) | `money.vo.test.ts`, `invoice-api.integration.test.ts` |
| **PHP Classes (PSR-4)** | `PascalCase.php` strictly matching class name & namespace | `IssueInvoiceHandler.php` |
| **Directories** | `kebab-case` (TS/JS/web/docs) or `PascalCase` (PHP PSR-4) | `value-objects/`, `purchase-orders/` |
| **Markdown Docs / ADRs** | `kebab-case.md`; ADRs zero-padded | `0014-postgresql-rls-multi-tenancy.md` |

---

## 3. Data, API, Event, Cache & Ops Naming Matrix

| Layer | Convention | Example | Anti-Pattern |
|---|---|---|---|
| **SQL Tables** | `snake_case`, **plural** nouns | `invoices`, `invoice_line_items`, `journal_entries` | `Invoice`, `tbl_invoice`, `invoice_data` |
| **SQL Columns** | `snake_case`, units/timezone explicit | `tenant_id`, `total_minor_units`, `issued_at`, `deleted_at` | `total`, `date`, `amountFloat`, `flag1` |
| **SQL Indexes** | `idx_<table>_<cols>` / `uq_<table>_<cols>` / `fk_<table>_<col>` / `chk_<table>_<rule>` | `uq_invoices_tenant_number`, `idx_invoices_tenant_status_due` | `index1`, `my_idx` |
| **REST URL Paths** | `kebab-case`, **plural** resource nouns, versioned | `/api/v1/purchase-orders/{id}/approve` | `/api/getOrders`, `/api/v1/purchaseOrder` |
| **JSON API Fields** | `camelCase` consistently (or `snake_case` if PHP/public standard — never mix!) | `invoiceNumber`, `dueAt`, `totalMinorUnits` | Mixing `tenant_id` and `invoiceNumber` |
| **Query Parameters** | `camelCase` (matching JSON) or `snake_case` | `?limit=50&cursor=...&sort=-issuedAt` | `?p=1&s=2&ord=d` |
| **Domain / Queue Events** | `<context>.<entity>.<past_tense>` (versioned in envelope) | `billing.invoice.issued`, `crm.deal.won` | `invoiceEvent`, `SEND_INVOICE` |
| **Redis / Cache Keys** | Colon-delimited, tenant-prefixed | `t:{tenantId}:billing:invoice:{id}` | `invoice_{id}` (missing tenant!) |
| **Object Storage Keys** | Slash-delimited, tenant-prefixed, immutable UUID | `tenants/{tenantId}/invoices/2026/01/{uuid}.pdf` | `uploads/invoice final (2).pdf` |
| **Environment Variables** | `SCREAMING_SNAKE_CASE`, service-prefixed | `DATABASE_URL`, `STRIPE_SECRET_KEY`, `JWT_ISSUER` | `db`, `key`, `secret1` |
| **Metrics (OpenTelemetry / Prometheus)** | `snake_case` with unit suffix | `http_request_duration_seconds`, `outbox_pending_messages_total` | `reqTime`, `queueCount` |

---

## 4. Temporal, Monetary & Unit Precision Rules

Always embed **unit/semantics** in ambiguous identifiers:
- **Timestamps (UTC instant):** suffix `_at` / `At` (`issued_at`, `expiresAt`, `created_at`).
- **Calendar dates (no time/TZ):** suffix `_date` / `Date` (`due_date`, `billingDate`).
- **Durations:** include unit (`timeoutMs`, `ttlSeconds`, `retentionDays`).
- **Money:** include unit (`subtotalMinorUnits`, `taxMinorUnits`, `currency` ISO-4217).
- **Percentages:** use basis points (`discountBps` where `10000 = 100%`) or explicit suffix (`taxRatePct` as fixed decimal string).

---

## 5. Forbidden Vague Identifiers

Never name modules, classes, variables, or tables: `data`, `info`, `item`, `obj`, `temp`, `tmp`, `val`, `res`, `mgr`, `util`, `utils`, `helper`, `misc`, `common`, `handler2`, `newInvoice`, `flag`.

---

## 6. Verification Checklist

- [ ] Zero mixed casing (`snake_case` vs `camelCase`) within the same API payload or module.
- [ ] All monetary, duration, and date/timestamp fields carry unambiguous unit suffixes.
- [ ] All cache keys and storage paths include `tenantId` prefix.
- [ ] Zero `I`-prefixed interfaces, `_`-prefixed private fields, or vague `utils`/`helper` files.
- [ ] Database constraints and indexes follow `pk_`/`uq_`/`idx_`/`fk_`/`chk_` naming conventions.
