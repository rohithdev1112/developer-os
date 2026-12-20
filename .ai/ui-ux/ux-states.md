# Explicit 4-State UI Contract (`loading` / `empty` / `error` / `success`)

> **Scope:** Mandatory state-machine discipline for every async view, query, widget, mutation, and upload across web applications. Zero blank white screens, zero silent failures, zero mystery spinners.  
> **Companion:** [motion-microinteractions.md](./motion-microinteractions.md) · [data-tables-grids.md](./data-tables-grids.md) · [accessibility-wcag.md](./accessibility-wcag.md)

---

## 1. The Four Mandatory States (`MUST`)

Every data-driven component or screen explicitly models a discriminated union rather than tangled boolean soup (`isLoading && !isError && data?.length === 0`):

```ts
type AsyncViewState<T> =
  | { status: 'loading'; previousData?: T }
  | { status: 'empty'; reason: 'no-data' | 'no-matches' }
  | { status: 'error'; error: UserFacingError; previousData?: T; retry: () => void }
  | { status: 'success'; data: T };
```

---

## 2. State-by-State Design Specification

### 1. `loading` — Perceived Speed & Zero Layout Shift
- **Use layout-matched skeletons** (matching actual card/row geometry, avatar circle, text bars, table columns) instead of centered full-page spinners for initial loads.
- **Delay indicator `150–200ms` (spinner/bar)** to prevent distracting flicker on fast cached responses; show skeletons immediately on cold route transitions only when geometry is reserved cleanly.
- **Refetching existing data:** Keep previous valid rows/KPIs mounted at slight visual dim or show a thin top progress bar / subtle `"Updating..."` pill — **never** wipe a table back to blank skeletons every time the user types a filter letter!
- **Skeleton restraint:** Subtle neutral shimmer (`opacity` pulse or gentle gradient slide at `1.6s`), paused cleanly under `prefers-reduced-motion: reduce`. Add `aria-busy="true"` on the container and a single `sr-only` polite status label (`"Loading invoices..."`).
- **Mutation buttons:** Show inline spinner inside the triggering button, preserve button width, prevent duplicate submits.

### 2. `empty` — Guided Next Action (Never Dead Ends)
Always distinguish **why** the list is empty and give a clear single next action:

| Empty Variant | Copy Pattern | Primary Action |
|---|---|---|
| **First-use / Zero data** | *"No invoices yet. Create your first invoice to bill clients and track payments."* | `Create invoice` (plus optional secondary `Import CSV`) |
| **Filtered / Search no-match** | *"No invoices match 'acme' with status Overdue."* | `Clear filters` |
| **Permission-restricted** | *"You don't have access to financial ledgers in this workspace."* | `Request access` / link to allowed view |
| **Completed / Inbox zero** | *"All caught up — 0 approvals pending."* (calm success tone) | Link to `View approved history` |

- Include a concise muted icon (`32–40px`), short title, 1–2 sentence explanation, and **1 clear CTA**. Never leave a raw `"No data"` string or empty table body.

### 3. `error` — Honest, Actionable Recovery
Never show blank screens, swallowed `catch {}` blocks, raw stack traces, SQL errors, or cryptic `"Something went wrong"` alone.

| Error Scope | UI Pattern | Required Elements |
|---|---|---|
| **Inline widget / card error** | Bounded card alert (rest of page stays usable!) | Clear cause, `Retry` button, optional correlation/request ID (`Ref: req_8f2a...`) |
| **Form / mutation error** | Field-linked inline errors + top alert summary | Preserves ALL user input; exact remediation guidance |
| **Full-page / route failure** | React Error Boundary + friendly recovery page | `Try again`, `Go to dashboard`, collapsible or subtle Support Reference ID |
| **Offline / Network drop** | Persistent non-blocking top banner | Clear offline notice, auto-retry on `online` event, disables irreversible submits gracefully |
| **401 / Session expired** | Re-auth prompt / modal preserving draft | Return user to exact page after sign-in without losing unsaved work |
| **403 Forbidden** | Clear access boundary state | States required role/permission and who can grant access |

- Map backend RFC 9457 Problem Details to user-safe copy; log technical detail + request ID internally to telemetry.

### 4. `success` — Proportional Confirmation & Undo
Calibrate feedback strength to action consequence:

| Action Scale | Appropriate Confirmation |
|---|---|
| **Trivial / reversible toggle** (pin, bookmark, filter, column hide) | Instant visual state update — **no toast spam** |
| **Standard CRUD** (note saved, status changed, deal updated) | Subtle auto-dismiss toast (`4–5s`, pause on hover/focus) with **Undo** button when reversible |
| **Asynchronous job** (CSV export, bulk email, report build) | Toast confirming start + persistent notification bell item with download link on finish |
| **High-stakes / irreversible** (invoice sent, payment charged, payout issued) | Inline banner or confirmation card summarizing entity ID, exact amount, timestamp, and next link (`View receipt`, `Download PDF`) |

---

## 3. Partial Failure & Stale Data Patterns

- **Dashboard resilience:** Load independent dashboard panels via isolated boundaries/queries so a slow or failing `Audit Feed` does not crash `Revenue KPIs`.
- **Bulk operations:** Report exact outcome (`"Updated 47 of 50 records. 3 failed — view details"`) with downloadable/filterable list of failed IDs and retry option.
- **Optimistic UI rules:** Allowed for low-risk reversible updates (archive, pin, drag reorder, toggle); **strictly prohibited** for payment captures, ledger postings, stock decrements, tax filing, or RBAC elevation. Always roll back visually and surface an error toast if the server rejects.

---

## 4. Verification Checklist

- [ ] Every async screen/widget tested explicitly under: slow network (3G throttle), empty response (`[]`), 500 error, 403 error, and happy path.
- [ ] Refetching preserves previous data cleanly without full-page skeleton flash.
- [ ] True empty (`no-data`) and filtered empty (`no-matches`) render distinct helpful CTAs.
- [ ] Error states preserve entered form data, include a working `Retry` button, and never leak stack traces.
- [ ] Toasts pause on hover/focus and announce politely to screen readers (`role="status"`).
