# Accessibility Specification (WCAG 2.2 Level AA)

> **Scope:** Mandatory accessibility engineering contract covering semantics, keyboard navigation, focus management, ARIA patterns, screen reader announcements, and WCAG 2.2 new criteria (target size, focus appearance, dragging alternatives, redundant entry, accessible auth).  
> **Companion:** [color-contrast.md](./color-contrast.md) · [components-anatomy.md](./components-anatomy.md) · [forms-ux.md](./forms-ux.md) · [motion-microinteractions.md](./motion-microinteractions.md)

---

## 1. Non-Negotiable Core Laws (`MUST`)

1. **Semantic HTML first.** Use native `<button>`, `<a href>`, `<input>`, `<select>`, `<label>`, `<table>`, `<ul>`, `<nav>`, `<main>`, `<dialog>` before reaching for `<div>` + ARIA. *First rule of ARIA: do not use ARIA when a native element provides the semantics.*
2. **Every control operable by keyboard alone.** No `onClick` on `<div>`/`<span>`; no mouse-only hover menus or drag-only Kanban actions.
3. **Never remove focus indicators.** Never apply `outline: none` without a custom `:focus-visible` indicator achieving `>= 3:1` contrast against both adjacent colors.
4. **No information by color, sound, or position alone.** Pair status colors with icons/text; pair error borders with inline text messages; avoid instructions like *"click the green button on the right."*
5. **Respect user preferences:** `prefers-reduced-motion`, `prefers-color-scheme`, `forced-colors` (Windows High Contrast), and browser zoom up to **200%** (reflow at **400%** / `320px` CSS width without 2D horizontal scroll for prose).

---

## 2. WCAG 2.2 AA Key Criteria Quick Reference

| Criterion | Requirement | Implementation Contract |
|---|---|---|
| **1.4.3 / 1.4.11 Contrast** | Text `>= 4.5:1` (large `>= 3:1`); UI boundaries & graphics `>= 3:1` | Enforce via semantic tokens in [color-contrast.md](./color-contrast.md) |
| **1.4.10 Reflow** | No 2D horizontal scroll at `320px` width (400% zoom) | Single-column reflow; data tables/code blocks scroll inside bounded `overflow-x-auto` containers |
| **2.4.11 Focus Not Obscured** | Focused element not completely hidden by sticky headers/footers/banners | Apply `scroll-margin-top: calc(var(--header-height) + 16px)` and `scroll-padding-bottom` on scroll containers |
| **2.4.13 Focus Appearance** | Clear visible focus ring (`>= 2px` perimeter, `>= 3:1` contrast change) | Shared `--shadow-focus-ring` / `outline: 2px solid var(--color-border-focus); outline-offset: 2px;` |
| **2.5.7 Dragging Movements** | Single-pointer alternative for every drag interaction | Kanban move-to-stage menu, slider text/arrow controls, reorder Up/Down buttons, resize step controls |
| **2.5.8 Target Size (Min)** | Pointer target `>= 24x24px` (or adequate spacing) | Standard controls `>= 32–36px` desktop, **`>= 44x44px` on touch/coarse pointers** |
| **3.3.7 Redundant Entry** | Don't force users to re-type data already entered in same session | Copy shipping→billing checkbox, preserve wizard inputs on Back/validation error |
| **3.3.8 Accessible Auth** | No cognitive function tests (memorizing passwords, CAPTCHAs blocking screen readers) | Allow paste + password managers (`autocomplete`), support Passkeys/SSO/magic links |

---

## 3. Document Landmarks & Skip Navigation

Every page shell provides:
- `<html lang="en">` (accurate BCP 47 tag, updated on locale switch).
- First focusable element: visually hidden **Skip to main content** link (`<a href="#main-content" class="sr-only focus:not-sr-only ...">`).
- Unique landmark labels when repeated (`<nav aria-label="Primary">`, `<nav aria-label="Breadcrumb">`).
- Descriptive `<title>` updated on SPA route changes (`Invoices — Acme ERP`).
- Logical heading outline: single `<h1>` per page, never skip levels (`h1` → `h3`) solely for font size.

---

## 4. Focus Management & Keyboard Contract

| Component | Key Bindings (`MUST`) | Focus Rule |
|---|---|---|
| **Modal / Dialog** | `Tab` / `Shift+Tab` loops inside; `Escape` closes | Move focus inside on open (first input or close button; `Cancel` on destructive `AlertDialog`); restore focus to exact trigger on close |
| **Menu / Dropdown** | `ArrowDown`/`ArrowUp`, `Home`/`End`, typeahead, `Enter`/`Space` activates, `Escape` closes | Trigger keeps `aria-expanded` + `aria-haspopup="menu"`; restore focus to trigger on close |
| **Tabs** | `ArrowLeft`/`ArrowRight` (roving `tabindex`), `Home`/`End` | `Tab` enters active tab and jumps straight to `role="tabpanel"` |
| **Combobox** | Typing filters; `ArrowDown`/`Up` highlights (`aria-activedescendant`); `Enter` picks; `Escape` closes | Focus remains inside text input |
| **SPA Route Navigation** | Standard link click | Scroll top and move focus to main heading or announce route via polite live region |

---

## 5. Live Regions & Screen Reader Announcements

Use live regions deliberately — over-announcing creates noise:
- **Status updates (toast, saved, filter count changed, export ready):** `role="status"` / `aria-live="polite" aria-atomic="true"`.
- **Urgent blocking errors (session expired, form submit failure summary, payment declined):** `role="alert"` / `aria-live="assertive"`.
- **Busy containers:** `aria-busy="true"` during refetch on table/panel; announce completion politely (*"Loaded 42 invoices"*).
- **Icon-only buttons:** Mandatory descriptive `aria-label` (e.g., `aria-label="Delete invoice INV-2026-0042"`, not just `"Delete"` inside a repeated table row!).
- **Decorative icons & dividers:** `aria-hidden="true"` and `focusable="false"`.
- **Images:** Informative images carry concise intent-driven `alt`; purely decorative images use `alt=""`; complex charts pair summary text or accessible data table toggle.

---

## 6. Automated + Manual Testing Protocol

Automated tooling (axe-core, Lighthouse, eslint-plugin-jsx-a11y) catches only **~30–40%** of real accessibility defects. Pair with manual checks:
1. **CI automated gate:** Run `@axe-core/playwright` on core routes (light + dark, empty + populated + modal open) — fail PR on any `serious` or `critical` violation.
2. **Keyboard-only pass:** Disconnect mouse; complete create → filter → edit → delete → modal cancel flows.
3. **200% zoom & `320px` reflow check:** Confirm zero clipped controls or overlapping text.
4. **Screen reader smoke test:** NVDA (Windows) / VoiceOver (macOS/iOS) on form errors, combobox selection, dialog trap, and toast announcements.
