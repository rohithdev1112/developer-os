# Enterprise Data Tables & Grids Specification

> **Scope:** High-density, accessible, virtualized tables and grids for CRM pipelines, ERP inventory/ledgers, billing invoices, and audit logs.  
> **Companion:** [typography.md](./typography.md) · [spacing-grid.md](./spacing-grid.md) · [ux-states.md](./ux-states.md) · [responsive-design.md](./responsive-design.md)

---

## 1. Visual Architecture & Alignment (`MUST`)

- **Column alignment contract:**
  - **Text, IDs, names, statuses, badges:** Left-aligned (`text-start`).
  - **Monetary amounts, quantities, percentages, counts:** Right-aligned (`text-end`) with `tabular-nums` and **matching header alignment**.
  - **Checkboxes, row expanders, standalone icons:** Center-aligned, fixed narrow width (`40–48px`).
  - **Actions column:** Right-aligned, sticky right on horizontal scroll when table exceeds viewport width.
- **Row styling:** Prefer crisp `1px solid var(--color-border-subtle)` horizontal dividers over heavy vertical Excel gridlines or aggressive zebra striping (use subtle zebra only for wide financial reconciliation sheets with `> 10` columns).
- **Sticky chrome:** Keep `<thead>` sticky (`top: 0`, solid opaque background + subtle bottom shadow when scrolled) and pin the primary identifier column (e.g., `Customer` or `Invoice #`) on horizontal overflow with a soft edge shadow indicating hidden scrolled content.
- **Header labels:** Concise, single-line (`whitespace-nowrap`), include units/currency once in header when uniform across rows (e.g., `Balance (USD)` or display ISO code per cell when mixed-currency!).

---

## 2. Scale & Virtualization Budgets

| Row Count (Rendered) | Strategy |
|---|---|
| `<= 50` rows | Standard DOM table (`<table>`) with client or server pagination |
| `50–200` rows | Server-side cursor/page pagination (recommended default `25–50/page`) |
| `> 200` rows (infinite/continuous scroll or dense ERP ledger) | Row virtualization (`@tanstack/react-virtual`) with fixed/measured row height; **never** mount 2,000+ DOM `<tr>` nodes |
| `> 10,000` records total | Server-side filtering, sorting, aggregation, and cursor pagination — never fetch full dataset to browser |

> **Pagination honesty:** Show exact counts only when server computes cheaply (or show `Showing 1–50 of 1,240+` / `Next` cursor buttons). Persist `page`, `sort`, `q`, and active filters **in the URL query string** so filtered views are bookmarkable and survive refresh/back button.

---

## 3. Toolbar, Search, Filtering & Saved Views

Top toolbar anatomy (single row on desktop, wrapping cleanly on tablet/mobile):
```text
[ Search (/ shortcut) ] [ Filter chips... ] [ + Filter ]    [ Density ] [ Columns ] [ Export ] [ Primary CTA ]
```

- **Global search shortcut:** Pressing `/` focuses search input when no input/textarea is focused; `Escape` clears/blurs.
- **Faceted filters:** Multi-select popover filters for Status, Owner, Date Range, Currency, Tag. Display **active filter chips** inline with instant `x` removal and a `Clear all` button when `>= 1` filter is active.
- **Saved views:** Allow enterprise users to save and switch filter/sort/column presets (`My open deals`, `Overdue > 30d`, `Pending approval`).
- **Column visibility & ordering:** Persist user column preferences (server profile or tenant-scoped localStorage), keeping the primary entity identifier locked visible so users can never hide everything.
- **Debounced query input:** `250–350ms` debounce with `AbortController` cancellation on superseded requests — prevent stale responses from overwriting newer searches.

---

## 4. Sorting & Multi-Column Behavior

- Only mark sortable columns with subtle sort cue on hover and persistent arrow when active; set `aria-sort="ascending" | "descending" | "none"` on `<th>`.
- Cycle: `asc` → `desc` → `default/none` (for non-primary columns) or toggle `asc ↔ desc` on primary date/amount column.
- Server-driven sorting `MUST` use explicit allowlisted sort keys; tie-break with stable unique ID (`id DESC`) to prevent duplicate/missing rows across pages.

---

## 5. Selection & Bulk Actions

- Header checkbox supports **three states**: `unchecked`, `indeterminate` (some selected), `checked` (current page selected).
- When `> 0` rows on page 1 are selected and more records exist across pages, display an explicit Gmail/Linear-style scope banner:
  - *"50 invoices on this page are selected. Select all 1,240 matching invoices?"*
- Floating **contextual bulk action bar** replaces secondary chrome cleanly (shows count, `Clear selection`, valid actions for the selected subset such as `Send reminder`, `Export CSV`, `Archive`, and hides/disables invalid actions with explanation).
- For partial bulk failures (e.g., 47 succeeded, 3 failed), show a clear breakdown report naming the exact 3 failed records and why — never generic `"Bulk update failed"`.

---

## 6. Row Interactions & Detail Access

- Clicking a primary entity link (or row outside interactive checkboxes/buttons) navigates to detail view or opens a slide-over inspector drawer.
- **Never** break native link semantics: the primary identifier cell (`INV-2026-0042`, `Acme Corp`) should be a real `<a href>` supporting `Cmd/Ctrl+Click` open-in-new-tab and right-click copy link.
- Keep `<= 2` inline quick-action icon buttons visible on hover/focus; put remaining actions inside a `...` (`MoreHorizontal`) overflow menu.
- Never hide critical actions behind hover-only controls on touch devices (`@media (hover: none)` keeps menu trigger visible).

---

## 7. Export UX

- Respect active filters, sort order, and visible columns (offer explicit choice: `Current filtered view` vs `Selected rows`).
- CSV/XLSX formula injection protection on server export (prefix cells starting with `=`, `+`, `-`, `@`, `\t`, `\r`).
- For large exports (`> 5,000` rows), trigger async background export job with toast/notification + downloadable link — never hang HTTP request until timeout.

---

## 8. Empty & Error States Inside Tables

- **Keep table headers & toolbar mounted** during loading and filtering so layout never collapses.
- Distinguish two empty states explicitly:
  - *True empty (0 records in tenant):* Illustration/icon + explanation + primary creation CTA (`Create first invoice`).
  - *Filtered empty (0 matches for current search/filters):* `"No invoices match 'acme' with status Overdue"` + one-click `Reset filters` button.
- On error, keep previous valid data visible where safe with a non-blocking error banner + `Retry` button rather than wiping the screen unnecessarily.

---

## 9. Responsive Behavior (`< 768px`)

- **Simple lists (invoices, contacts, tickets):** Transform rows into stacked **summary cards** showing primary title, status badge, key right-aligned metric, and secondary metadata line.
- **Dense comparison / financial ledger grids:** Keep semantic `<table>` inside `overflow-x-auto` wrapper with **pinned first identifier column**, visible edge-scroll shadow indicator, and optional horizontal swipe hint — never squish 9 columns into 40px illegible strips.
