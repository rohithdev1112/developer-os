# CRM & ERP Operational Dashboard UX Specification

> **Scope:** Information architecture, KPI hierarchy, command palette, activity timelines, workflow approvals, and multi-tenant workspace clarity for CRM, ERP, inventory, and operations products.  
> **Companion:** [data-tables-grids.md](./data-tables-grids.md) · [billing-invoice-ux.md](./billing-invoice-ux.md) · [ux-states.md](./ux-states.md)

---

## 1. Operational Layout Hierarchy (`MUST`)

Design dashboards around **decisions and exceptions**, not vanity charts. Every above-the-fold band answers three questions in order:
1. **What needs attention right now?** (Overdue approvals, SLA breaches, low-stock alerts, failed syncs, stalled deals)
2. **How are core metrics trending vs target/prior period?** (4 max primary KPI cards — never a wall of 12 equal-weight counters)
3. **Where do I act next?** (Actionable work queue table, pipeline board, or direct drill-down links)

```text
┌────────────────────────────────────────────────────────────────────┐
│ Topbar: Workspace Switcher | Global Search (⌘K) | Alerts | Profile │
├──────────┬─────────────────────────────────────────────────────────┤
│ Sidebar  │ Page Header: Title · Date Range · Primary CTA           │
│ (240px)  ├─────────────────────────────────────────────────────────┤
│          │ Row 1: 3–4 Primary KPI Strip (Metric + Delta + Spark)   │
│ Nav      ├──────────────────────────────────┬──────────────────────┤
│ Groups   │ Row 2 (8 cols): Primary Chart /  │ (4 cols): Needs      │
│          │ Pipeline Trend (click-to-filter) │ Attention / Approvals│
│          ├──────────────────────────────────┴──────────────────────┤
│          │ Row 3 (12 cols): Actionable Work Queue Table            │
└──────────┴─────────────────────────────────────────────────────────┘
```

---

## 2. KPI Card Anatomy (High-Signal, Zero Fluff)

Every KPI card contains:
- **Concise metric label** (`Net Revenue`, `Open Pipeline`, `Days Sales Outstanding`, `Low-Stock SKUs`).
- **Hero value** (`tabular-nums`, explicit unit/currency, compact format only when exact value is shown on hover/tooltip, e.g., `$1.42M` → tooltip `$1,421,840.50`).
- **Comparative delta** vs unambiguous baseline (`+8.4% vs prior 30d`, `-$12.4k vs budget`), colored semantically **according to metric polarity** (e.g., rising churn or rising DSO is `danger`, NOT `success`!).
- **Drill-down target:** Clicking the KPI navigates straight to the pre-filtered source table backing that exact number.
- **Data freshness cue:** Timestamp (`Updated 2m ago`) or `Live` badge where lag matters (inventory, ledger, webhook queues).

### Anti-Patterns (`MUST NOT`)
- Hardcoded mock numbers, fake trend lines, or arbitrary "AI Confidence 94%" badges with no underlying model.
- Pie/donut charts with `> 5` slices (use horizontal sorted bar chart instead).
- Dual-axis line charts that visually exaggerate correlation (use stacked small-multiple charts sharing the same X-axis).
- Truncated Y-axis starting above `0` on bar charts (always start bar charts at `0`).

---

## 3. Global Search & Command Palette (`Cmd/Ctrl + K`)

Every serious CRM/ERP supports fast keyboard navigation:
- **Unified search across entities:** Accounts, Contacts, Deals, Invoices, SKUs, Purchase Orders — grouped by entity type with keyboard-navigable rows and concise disambiguating metadata (e.g., `Acme Corp · USD · Owner: Maya`).
- **Quick actions:** `Create invoice`, `New lead`, `Switch tenant`, `Toggle dark mode`, `Go to Approvals`.
- **Recent items:** Shown immediately when query is empty (last 5–8 visited records).
- **Performance:** Instant local filtering for navigation/actions; debounced server search (`200ms`) with `AbortController` for entities; respect user RBAC & tenant scope strictly.
- **Accessibility:** `role="dialog"`, `role="combobox"`, `aria-activedescendant`, `Enter` navigates, `Escape` closes and returns focus.

---

## 4. Entity Detail Page (Record 360 View)

Recommended 2-column enterprise record layout (CRM Account, Deal, Supplier, Purchase Order):
- **Header bar (sticky on scroll):** Entity avatar/icon, title, primary status badge (editable workflow stepper if state machine exists), key summary figures (`Value`, `Stage`, `Close date`), `Primary action` + overflow menu.
- **Main column (65–70%):** Tabbed domain content (`Overview`, `Line Items`, `Invoices`, `Documents`, `Related Records`) + inline editable fields.
- **Side rail / Activity timeline (30–35%):** Chronological unified feed merging notes, emails, calls, status transitions, and **immutable audit events** (who changed what from `X` → `Y`, timestamp with timezone). Filterable by event type (`All`, `Comments`, `Changes`, `System`).

---

## 5. Multi-Tenant & Role-Aware UX

- **Unambiguous tenant/workspace indicator:** Always display current Organization / Legal Entity / Warehouse in the top chrome (critical when users manage multiple subsidiaries or client tenants to prevent cross-entity billing/inventory errors).
- **Environment ribbon:** Non-production environments (`Staging`, `Sandbox`, `Test Mode`) show a persistent, unmistakable high-contrast banner so users never mistake test invoices/orders for live production records.
- **Permission handling:**
  - Hide actions belonging to completely unrelated modules; disable (with explanatory tooltip: `"Requires Finance Admin role"`) actions the user expects to see in context.
  - Always enforce authorization server-side — UI hiding is purely ergonomic.
- **Approval workflows:** State clearly who is awaiting action, SLA deadline, policy rule triggered, diff of requested changes (`Credit limit: $25,000 → $50,000`), and require optional/mandatory comment on `Reject`.

---

## 6. Kanban / Pipeline Boards (CRM & Warehouse Ops)

- Column headers display **stage name + count + aggregate value** (`Proposal · 14 · $284,000`).
- **Keyboard alternative to drag-and-drop (WCAG 2.2 SC 2.5.7):** Every draggable card includes a stage-move control (`Move to stage...`) in its focusable card menu so drag-and-drop is never the *only* way to update status.
- Optimistic move with instant rollback + inline error toast if server workflow guard rejects the transition (e.g., missing required `Close Reason`).
- Limit card content to `3–4` scannable fields (Title, Account, Amount, Next action / overdue badge).

---

## 7. Real-Time & Collaboration Hygiene

- Show gentle `"3 new updates · Refresh"` pill above long tables rather than auto-shifting rows under the user's cursor mid-click.
- Display active conflict banner when two operators edit the same record (`optimistic concurrency` / ETag mismatch) offering side-by-side diff rather than silently overwriting the teammate's edit.
