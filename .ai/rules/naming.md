# Rule: Naming Conventions

> **Scope:** Files, directories, symbols, routes, database objects, env vars, CSS tokens, and Git branches.  
> **Companion:** [../standards/naming.md](../standards/naming.md).

---

## 1. Cross-Layer Naming Matrix

| Artifact | Convention | Valid Example | Invalid Example |
|---|---|---|---|
| TS/JS variables, functions, methods | `camelCase` | `calculateTaxAmount` | `calc_tax`, `CalcTax` |
| TS/JS classes, interfaces, types, React components | `PascalCase` | `InvoiceSummaryCard` | `invoiceSummaryCard`, `IInvoice` |
| True constants / env vars | `UPPER_SNAKE_CASE` | `MAX_RETRY_ATTEMPTS`, `DATABASE_URL` | `maxRetry`, `dbUrl` |
| TS/JS filenames (modules/services/hooks) | `kebab-case` | `invoice-service.ts`, `use-debounce.ts` | `invoiceService.ts`, `utils.ts` |
| React component files | `PascalCase` or repo-consistent `kebab-case` (never mix within one repo) | `InvoiceTable.tsx` | Mixing `card.tsx` and `Modal.tsx` |
| Next.js App Router segments | `kebab-case` | `app/(dashboard)/billing-history/page.tsx` | `app/BillingHistory/page.tsx` |
| PHP classes, enums, traits, files (PSR-4) | `PascalCase` matching filename | `PostInvoiceHandler.php` | `post_invoice.php` |
| PHP methods & properties | `camelCase` | `public function markPaid()` | `mark_paid()` |
| REST endpoints | plural `kebab-case` nouns | `/api/v1/purchase-orders/{id}/lines` | `/api/v1/getPurchaseOrder` |
| SQL tables & columns | `snake_case`, plural tables | `invoice_line_items.unit_price_cents` | `InvoiceLine.UnitPrice` |
| SQL constraints & indexes | `pk_`, `fk_`, `uq_`, `ck_`, `idx_` prefixes | `idx_invoices_tenant_status` | `index1`, `my_idx` |
| MongoDB collections / fields | `snake_case` (or `camelCase` consistently per repo; never mix) | `audit_logs`, `tenant_id` | Mixing `tenantId` & `tenant_id` |
| JSON API payload fields | `camelCase` (consistent across API boundary) | `{ "tenantId": "...", "dueDate": "..." }` | Mixing `due_date` & `dueDate` |
| CSS custom properties / design tokens | `--<category>-<role>-<variant>` | `--color-surface-elevated` | `--bg2`, `--darkGray` |
| Git branches | `<type>/<ticket>-<slug>` | `feat/bil-142-idempotent-refunds` | `fix-stuff`, `dev2` |

---

## 2. Semantic Precision Rules

### DO (`MUST`)
- **Prefix booleans:** `is`, `has`, `can`, `should`, `allow` (`isPublished`, `hasOverdueBalance`, `canApprove`).
- **Include units and currency:** `timeoutMs`, `maxUploadBytes`, `unitPriceCents`, `taxRateBps` (basis points), `ttlSeconds`.
- **Use domain verbs for actions:** `postInvoice`, `voidPayment`, `assignLead`, `reconcileLedger` — not generic `process`, `handle`, `do`, `manage`.
- **Distinguish sync vs async semantics clearly** only when both exist; do not add Hungarian `Async` suffixes everywhere.
- **Name test files with mirror paths:** `invoice-service.test.ts` or `InvoiceServiceTest.php`.

### DON'T (`MUST NOT`)
- Never create junk-drawer filenames: `helpers.ts`, `utils.ts`, `common.ts`, `misc.ts`, `temp.ts`, `data.ts`. Name by domain capability (`money-format.ts`, `date-range.ts`, `csv-sanitizer.ts`).
- Never prefix TypeScript interfaces with `I` (`IUserRepository` → `UserRepository`).
- Never use cryptic abbreviations (`usr`, `invDt`, `ctx2`, `mgr`, `svc`, `tmp`). Standard domain acronyms (`id`, `url`, `http`, `sql`, `sku`, `tax`, `vat`, `api`) are allowed.
- Never name a secret or token variable in a way that triggers accidental logging; avoid dumping raw `config` or `env` objects.

---

## 3. Event & Queue Naming
- Domain events: **past tense** `<domain>.<entity>.<event>` (e.g., `billing.invoice.posted`, `crm.lead.converted`).
- Background jobs/commands: **imperative** `<domain>.<action>` (e.g., `billing.send_invoice_email`, `erp.sync_inventory`).
- Metric names: `<service>_<subsystem>_<name>_<unit>` (e.g., `api_http_request_duration_seconds`).
