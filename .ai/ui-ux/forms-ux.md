# Forms & Data Entry UX Specification

> **Scope:** High-completion, low-error form architecture for enterprise CRUD, settings, onboarding, and multi-step financial workflows.  
> **Companion:** [components-anatomy.md](./components-anatomy.md) · [accessibility-wcag.md](./accessibility-wcag.md) · [ux-states.md](./ux-states.md)

---

## 1. Layout & Visual Flow (`MUST`)

- **Single-column default.** Forms in a single vertical column scan cleanly, avoid ambiguous tab order, and adapt effortlessly to mobile.
  - Exception: tightly coupled short pairs may sit on one row (`City / State / Postal Code`, `First / Last Name`, `Currency / Amount`, `Start / End Date`).
- **Constrain reading width:** `max-width: 640px–720px` for settings/create forms; left-align labels **above** inputs (top-aligned labels reduce eye travel and survive i18n text expansion).
- **No placeholder-as-label.** Every control `MUST` have a persistent visible `<label htmlFor={id}>`. Placeholders show format examples only (e.g., `e.g., INV-2026-0042`), never critical rules or constraints.
- **Optional vs Required clarity:** If most fields are required, mark the few exceptions with `(optional)`. If mixed, mark required fields consistently and provide an explicit accessible cue (`required` / `aria-required="true"`), never a mysterious bare red asterisk with no explanation.

---

## 2. Validation Timing & Error Messages

Follow the **Reward Early, Punish Late** strategy:

| Event | Behavior |
|---|---|
| **First typing (clean/untouched)** | Do **NOT** shout red errors while the user is halfway through typing an email or tax ID. |
| **On `blur` (touched)** | Validate field-level format/constraints and show clear inline message if invalid. |
| **While editing an invalid field** | Re-validate live on `change` so the error **clears the instant it becomes valid**. |
| **On `submit`** | Validate all fields (client schema + server response), move focus to the **first invalid field** (or an error summary banner above the form for long multi-section forms), and preserve all user input. |
| **Server-side / API errors (409, 422)** | Map RFC 9457 / field error payloads directly to matching form fields; display non-field errors (conflict, expired token, rate limit) in a top inline alert with recovery action. |

### Writing Actionable Error Messages
Every error message states **(1) what went wrong** and **(2) how to fix it**:
- Bad: `Invalid input`, `Error 422`, `Bad value`.
- Good: `Enter a valid ISO date in YYYY-MM-DD format.`, `Tax ID must be 9 digits (e.g., 12-3456789).`, `Invoice number INV-2026-014 already exists. Use the next available number: INV-2026-015.`

---

## 3. Input Craft & Format Assistance

- **Match native `inputMode` and `type`:** `email`, `tel`, `url`, `inputMode="numeric"` (OTP/ZIP), `inputMode="decimal"` (amounts — avoid `<input type="number">` for currency/IDs because scroll wheels accidentally mutate values and leading zeros strip).
- **Explicit `autocomplete` tokens:** `name`, `email`, `organization`, `street-address`, `postal-code`, `cc-number`, `one-time-code` (enables password manager & autofill accuracy).
- **Copy/paste resilience:** Never block paste on email confirmation, passwords, OTPs, IBANs, or API keys. Strip leading/trailing whitespace and harmless separators (`spaces`, `-`) automatically on blur/submit.
- **Character / password rules:** Show password requirements *before* submission with live neutral-to-success checkmarks; always include a Show/Hide password toggle (`aria-pressed`).
- **Date & time inputs:** Clearly state timezone context (e.g., `UTC` or `America/New_York`); accept keyboard-typed dates alongside calendar pickers — never trap enterprise users in click-only month carousels for birthdates or fiscal years.
- **File uploads:** Drag-and-drop zone + explicit click button, accept/size limits stated *up front*, per-file progress bar, retry/remove controls, inline MIME/size validation errors.

---

## 4. Save, Submit & Dirty-State Protection

- **Sticky action bar** for long settings/record pages: stays pinned at bottom edge when scrolled, shows clear state (`Unsaved changes` badge + `Discard` + `Save changes`), fades out or disables gracefully when clean.
- **Auto-save vs explicit Save:**
  - *Explicit Save:* Financial documents, RBAC permissions, tax rates, destructive configs, customer-facing templates (requires deliberate commit + audit trail).
  - *Auto-save (debounced `600–1000ms`):* Draft notes, CRM call logs, layout preferences — always show subtle live status (`Saving...` → `Saved at 14:22` → `Offline — queued` or `Save failed · Retry`).
- **Unsaved changes guard:** Intercept in-app route transitions and `beforeunload` when `isDirty && !isSubmitting`. Present a clear choice (`Stay and keep editing` vs `Discard changes`).
- **Double-submit prevention:** Disable submit / guard with in-flight ref AND send an `Idempotency-Key` header on mutating financial or creation POST requests.

---

## 5. Multi-Step Wizards

- Reserve wizards only for genuinely sequential, complex flows (onboarding, bulk import mapping, payroll run, multi-entity setup) — don't split a 6-field form into 3 pointless clicks.
- Show explicit step indicator (`Step 2 of 4: Tax Configuration`) with completed/current/upcoming states; allow clicking back to completed steps without losing entered values.
- Persist wizard draft state (server draft or scoped sessionStorage — **never** sensitive PII/tokens/secrets in `localStorage`) so accidental refresh doesn't destroy 10 minutes of work.
- Final step displays a **scannable review summary** with inline `Edit` links jumping straight back to each step before final commit.

---

## 6. Inline Editing (CRM / ERP Detail Views)

- Click-to-edit / focus-to-edit field clearly reveals an input border on hover/focus.
- `Enter` commits (single-line), `Cmd/Ctrl+Enter` commits (multiline), `Escape` cancels and reverts.
- Optimistic update allowed only on low-risk fields (labels, notes, star/pin) with automatic rollback + error toast on failure. Require confirmed server response for status transitions, totals, or ownership transfers.

---

## 7. Accessibility & Keyboard Checklist

- [ ] Every input paired with visible `<label>` via `htmlFor`/`id`; helper and error text linked via `aria-describedby`.
- [ ] Related radios/checkboxes grouped inside `<fieldset>` + `<legend>`.
- [ ] `inputMode` + `autocomplete` set; zero `<input type="number">` for currency/ZIP/SKU/OTP.
- [ ] Failed submit focuses first invalid field (or error summary linking directly to each invalid input).
- [ ] Dirty-state navigation guard active on multi-field edit pages.
- [ ] Mobile inputs `>= 16px` font size with zero horizontal clipping.
