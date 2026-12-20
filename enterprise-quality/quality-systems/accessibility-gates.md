# Accessibility Gates

> **Type:** Mandatory Accessibility Gate Specification (WCAG 2.2 Level AA)  
> **Base Contract:** [AGENTS.md](../../AGENTS.md) · [ui-ux/accessibility-wcag.md](../../.ai/ui-ux/accessibility-wcag.md) · [color-contrast.md](../../.ai/ui-ux/color-contrast.md) · [motion-microinteractions.md](../../.ai/ui-ux/motion-microinteractions.md)  
> **Companions:** [accessibility-wcag.md (checklist)](../../checklists/accessibility-wcag.md) · [frontend-ui.md](../../checklists/frontend-ui.md) · [frontend/accessibility.md](../../.ai/frontend/accessibility.md) · [frontend-ui-review.md](../../.ai/reviews/frontend-ui-review.md)

---

## 1. Compliance Matrix (WCAG 2.2 AA)

| Gate ID | Dimension | Standard / Criterion | Pass Threshold | Block Condition |
|---|---|---|---|---|
| `A11Y-G1` | Automated Audit | `@axe-core/playwright` / Lighthouse A11y | `0` Critical, `0` Serious violations; Lighthouse `>= 95` | Any Critical or Serious violation |
| `A11Y-G2` | Semantics & Structure | HTML5 landmarks, headings, labels, ARIA | 100% interactive controls semantic & named | Clickable `div`/`span`, missing form label, skipped `h1` |
| `A11Y-G3` | Keyboard & Focus | 2.1.1, 2.4.7, 2.4.11 (Focus Not Obscured), 2.5.7 (Dragging) | Complete flow keyboard-only; focus ring `>= 3:1` visible | Keyboard trap, lost focus on modal close, obscured focus |
| `A11Y-G4` | Contrast & Reflow | 1.4.3, 1.4.10, 1.4.11, 2.5.8 (Target Size) | Text `>= 4.5:1` / large `>= 3:1`; UI `>= 3:1`; target `>= 24x24px` | Contrast fail, horizontal scroll at `320px`, color-only state |
| `A11Y-G5` | Screen Reader & Motion | 4.1.3 (Status Messages), `prefers-reduced-motion` | Primary journeys verified with NVDA/VoiceOver; motion suppressed | Silent async errors, unannounced modal, unmuted autoplay |

---

## 2. Contrast & Target Size Thresholds

| Element Class | Minimum Ratio / Dimension | Target | WCAG Ref |
|---|---|---|---|
| Normal text (`< 24px` regular / `< 18.66px` bold) | `>= 4.5:1` | `>= 7.0:1` | 1.4.3 / 1.4.6 |
| Large text (`>= 24px` regular / `>= 18.66px` bold) | `>= 3.0:1` | `>= 4.5:1` | 1.4.3 |
| UI component boundaries, icons, focus rings, chart series | `>= 3.0:1` | `>= 4.5:1` | 1.4.11 |
| Interactive pointer target (web) | `>= 24 x 24 px` | `40–44 x 40–44 px` | 2.5.8 |
| Interactive touch target (mobile iOS / Android) | `>= 44 x 44 pt` / `48 x 48 dp` | `>= 48 px` | Platform HIG |
| Viewport reflow / browser zoom | `320px` CSS width / `200%` zoom | `400%` text zoom | 1.4.4 / 1.4.10 |

---

## 3. Operational Accessibility Gate Checklist

### Document Structure & Semantics `[BLOCKER]`

- [ ] `<html lang="...">` declared accurately; unique descriptive `<title>` per route.
- [ ] Semantic landmarks (`<header>`, `<nav>`, `<main>`, `<footer>`, `<aside>`) wrap page regions cleanly.
- [ ] Single `<h1>` per page with logical non-skipped heading hierarchy.
- [ ] Actions use `<button type="button|submit">`; navigation uses `<a href>`. Zero click-only `<div>` / `<span>`.
- [ ] Data tables use `<table>`, `<thead>`, `<tbody>`, `<th scope="col|row">`, and accessible captions/labels per [data-tables-grids.md](../../.ai/ui-ux/data-tables-grids.md).
- [ ] Meaningful images carry descriptive `alt` text; decorative visuals use `alt=""`; decorative icons use `aria-hidden="true"`.
- [ ] Zero invalid, redundant, or conflicting ARIA roles/attributes.

### Keyboard Navigation & Focus Management `[BLOCKER]`

- [ ] Complete critical user journeys succeed using keyboard only (`Tab`, `Shift+Tab`, `Enter`, `Space`, `Arrow` keys, `Escape`).
- [ ] Skip-to-content link provided as first focusable control on layout shell.
- [ ] Visible `:focus-visible` indicator meets `>= 3:1` contrast against adjacent surfaces.
- [ ] Focused element is never obscured by sticky headers, footers, banners, or drawers (WCAG 2.2 Focus Not Obscured).
- [ ] Dialogs, drawers, and popovers trap focus while open, dismiss on `Escape`, and restore focus to the trigger element on close.
- [ ] Drag-and-drop interactions expose single-pointer and keyboard equivalents (WCAG 2.2 Dragging Movements).
- [ ] No positive `tabindex` (`> 0`) breaking logical DOM tab order.

### Forms, Errors & Live Regions `[BLOCKER]`

- [ ] Every input has a programmatically linked `<label htmlFor>` (placeholders never substitute for labels) per [forms-ux.md](../../.ai/ui-ux/forms-ux.md).
- [ ] Validation errors set `aria-invalid="true"` and link error text via `aria-describedby`.
- [ ] Required fields indicated both visually and programmatically (not color alone).
- [ ] Async status messages, toast feedback, and upload progress announce via `aria-live="polite"`; critical errors via `assertive`.
- [ ] All four UI states (loading, empty, error, success) communicate accessible status per [ux-states.md](../../.ai/ui-ux/ux-states.md).
- [ ] Authentication flows avoid cognitive function tests without accessible alternatives (WCAG 2.2 Accessible Authentication).

### Color, Contrast, Responsive & Dark Mode `[HIGH]`

- [ ] Light and dark mode themes pass contrast checks across all semantic tokens per [dark-mode.md](../../.ai/ui-ux/dark-mode.md) and [design-tokens.md](../../.ai/ui-ux/design-tokens.md).
- [ ] Color is never the sole carrier of meaning (paired with icon, text label, or pattern).
- [ ] Layout remains usable without horizontal scrolling or clipped controls at `320px` width and `200%` zoom.
- [ ] Interactive target sizing meets Section 2 minimums on web and mobile.

### Motion, Media & Complex Widgets `[HIGH]`

- [ ] `prefers-reduced-motion: reduce` disables parallax, auto-play carousels, sweeping camera motion, and non-essential animations.
- [ ] Auto-playing video/audio provides pause/stop/mute controls; prerecorded media includes captions/transcripts.
- [ ] Complex widgets (charts, data grids, 3D canvases) expose semantic HTML/text alternatives and never trap focus.
- [ ] Timeouts warn users and allow extension before session/form data loss.

### Automated & Manual Verification `[STANDARD]`

- [ ] `@axe-core/playwright` suite integrated in CI with zero Critical/Serious violations per [e2e-playwright.md](../../.ai/testing/e2e-playwright.md).
- [ ] Lighthouse Accessibility audit score `>= 95` on representative routes.
- [ ] Manual screen-reader smoke pass (NVDA / VoiceOver) completed for new or modified forms, tables, and modal flows.
- [ ] Visual regression snapshots updated and checked per [visual-regression.md](../../.ai/testing/visual-regression.md).

---

## 4. Pass / Conditional / Block Criteria

| Disposition | Criteria |
|---|---|
| **PASS** | `A11Y-G1`–`A11Y-G4` 100% green; `0` Critical/Serious axe findings; manual screen-reader check passed for modified flows |
| **CONDITIONAL** | Moderate/Minor automated advisory only (e.g., third-party widget outside repo control) with tracked ticket and remediation SLA `<= 30 days` |
| **BLOCK** | Any Critical/Serious axe finding, keyboard trap, missing form label, contrast failure on text/controls, color-only error state, or unreduced motion breach |

---

## 5. Gate Evidence Record

| Field | Required Value |
|---|---|
| Routes / Flows Tested | Explicit route list + component states |
| Automated Audit Result | Tool, version, Critical / Serious / Moderate / Minor counts, Lighthouse score |
| Manual Assistive Tech Pass | Browser + screen reader tested (NVDA / VoiceOver / TalkBack) |
| Disposition & Approver | `PASS` / `CONDITIONAL` / `BLOCK` + reviewer |
