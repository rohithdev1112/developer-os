# Accessibility Standards (WCAG 2.2 AA)

> **Scope:** Non-negotiable accessibility engineering requirements covering semantic HTML, keyboard navigation, focus management, ARIA, contrast, forms, live regions, motion, and verification tooling.  
> **Companion:** [components.md](./components.md), [forms.md](./forms.md), [animations.md](./animations.md), [testing.md](./testing.md).

---

## 1. Compliance Target

Target **WCAG 2.2 Level AA** across every public and authenticated web workflow. Accessibility is a correctness and legal requirement—never a post-launch polish pass.

---

## 2. Semantic HTML & Document Structure

1. **First rule of ARIA:** use native HTML elements (`<button>`, `<a href>`, `<input>`, `<select>`, `<dialog>`, `<table>`, `<nav>`, `<main>`, `<header>`, `<footer>`) before reaching for ARIA roles.
2. **Landmarks & skip link:** every page has one `<main id="main-content">`, a skip link (`Skip to main content`) as the first focusable element, and labeled navigation landmarks when multiple `<nav>` exist (`aria-label="Primary"`, `aria-label="Breadcrumbs"`).
3. **Heading hierarchy:** exactly one `<h1>` per page describing the primary view; never skip heading levels (`h1 → h3`) for visual sizing—use typography utilities instead.
4. **Interactive distinctions:**
   - Navigation that changes URL → `<a href>` / Next.js `<Link>`.
   - Action that mutates state or opens an overlay → `<button type="button">`.
   - Never attach `onClick` to `<div>`, `<span>`, or `<li>` to simulate buttons/links.
5. **Tables:** use `<table>`, `<thead>`, `<tbody>`, `<th scope="col">` (or `scope="row"`), and `<caption>` (may be `sr-only`) for tabular data. Use CSS grid/flex only for non-tabular card layouts.

---

## 3. Keyboard Navigation & Focus Management (WCAG 2.2)

- **100% keyboard operable:** every interactive action must work via `Tab`, `Shift+Tab`, `Enter`, `Space`, `Escape`, and arrow keys (for composite widgets: tabs, menus, radiogroups, comboboxes).
- **Visible focus indicators (`:focus-visible`):** minimum **2px solid** outline with **>= 3:1** contrast against adjacent colors. Never apply `outline: none` without a clear replacement.
- **Focus Not Obscured (WCAG 2.2 AA 2.4.11):** sticky headers, footers, cookie banners, and drawers must never completely cover the currently focused element (`scroll-padding-top` matching sticky header height).
- **Overlays & Dialogs:** trap focus inside open modals/drawers, move initial focus sensibly (first input or close button), close on `Escape`, and **restore focus to the triggering element** on close.
- **No positive `tabIndex`:** only use `tabIndex={0}` (focusable in DOM order) or `tabIndex={-1}` (programmatic focus target / roving tabindex).
- **Target Size (WCAG 2.2 AA 2.5.8):** interactive controls must be at least **24×24 CSS px** (prefer **44×44 px** on touch interfaces).
- **Dragging Movements (WCAG 2.2 AA 2.5.7):** any drag-and-drop workflow (kanban, sortable lists, sliders) must provide a non-drag single-pointer/keyboard alternative (move up/down buttons or keyboard reorder).

---

## 4. Color, Contrast & Visual Affordances

| Element | Minimum Contrast Ratio |
|---|---|
| Normal body text (< 18pt / < 14pt bold) | **4.5:1** |
| Large text (>= 18pt / >= 14pt bold) | **3:1** |
| UI component boundaries, icons conveying meaning, focus rings | **3:1** |

- **Never rely on color alone** to communicate status, error, or required state—pair color with icon, text label, or pattern (e.g., red badge *plus* `"Overdue"` text).
- Support **200% browser zoom** and **320px viewport width** reflow without horizontal scrolling or clipped controls.
- Respect OS high-contrast / `forced-colors: active` mode (avoid critical UI relying solely on `box-shadow` or background gradients).

---

## 5. ARIA, Labels & Live Regions

- **Every icon-only button** must have an accessible name (`aria-label="Delete invoice"`), and its decorative `<svg>` must carry `aria-hidden="true"`.
- **Dynamic announcements:**
  - Urgent errors / validation failures → `role="alert"` (`aria-live="assertive"`).
  - Non-urgent status updates (copied, saved toast, result count updated) → `role="status"` (`aria-live="polite"`).
  - Keep live region containers mounted before updating their text so screen readers reliably announce changes.
- **Decorative images:** `alt=""` (empty string) + `aria-hidden="true"` where appropriate. Informative images: concise descriptive `alt` without redundant `"image of"`.
- **Page title & route announcements:** update `<title>` on every route so screen readers and browser tabs reflect the active view.

---

## 6. Forms, Auth & Cognitive Accessibility

- Follow [forms.md](./forms.md) for `<label htmlFor>`, `aria-invalid`, `aria-describedby`, and `autoComplete`.
- **Accessible Authentication (WCAG 2.2 AA 3.3.8):** never block paste in password/OTP fields, avoid cognitive-function-test puzzles without alternatives, and support password managers / passkeys.
- Respect `prefers-reduced-motion: reduce` on all transitions, smooth scrolling, and skeletons.
- Allow users to pause/stop auto-updating carousels, tickers, or flashing content.

---

## 7. Verification Gates

1. **Automated:** `eslint-plugin-jsx-a11y` (strict recommended rules) + `@axe-core/playwright` failing CI on `serious` / `critical` violations.
2. **Manual QA checklist per PR affecting UI:**
   - Tab end-to-end through the changed flow without mouse.
   - Verify visible focus ring and logical order, including Escape + focus restoration on overlays.
   - Verify 200% zoom and 320px mobile reflow.
   - Verify light & dark theme contrast ratios.
   - Spot-check live announcements with a screen reader (NVDA/VoiceOver) for complex widgets.

---

## 8. Anti-Patterns (Review Rejections)

- Clickable `<div onClick={...}>` or `<span onClick={...}>` without keyboard/role parity.
- Icon-only buttons missing `aria-label`.
- `outline: none` / `focus:outline-none` without `focus-visible:ring-*`.
- Hand-rolled modal dialogs lacking focus trap, Escape dismissal, and focus restoration.
- Placeholder text replacing visible `<label>` elements.
- Using `aria-hidden="true"` on a container holding focusable controls.
- Auto-playing motion ignoring `prefers-reduced-motion`.
