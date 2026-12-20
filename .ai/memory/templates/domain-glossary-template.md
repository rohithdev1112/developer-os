# Domain Glossary Memory Template

> Prevents naming drift across DB tables, API payloads, DTOs, UI labels, and AI-generated code.

| Canonical Term | Exact Meaning | DB Table / Column | API Field | Avoid Synonyms |
|---|---|---|---|---|
| `Tenant` | Isolated customer organization/workspace | `tenants.id` | `tenantId` | `org`, `company`, `client` (unless explicitly modeled) |
| `Account` | B2B customer record in CRM | `crm_accounts.id` | `accountId` | `customer` (when ambiguous with billing) |
| `Invoice` | Immutable fiscal billing document once issued | `invoices.id` | `invoiceId` | `bill`, `receipt` |
| `JournalEntry` | Balanced double-entry ledger posting | `journal_entries.id` | `journalEntryId` | `txn`, `paymentLog` |
| `<TERM>` | `<DEFINITION>` | `<TABLE.COL>` | `<FIELD>` | `<FORBIDDEN_TERMS>` |

## Rule
Use the **Canonical Term** identically across schema, domain types, API contracts, tests, and documentation.
