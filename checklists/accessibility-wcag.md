# Accessibility Checklist (WCAG 2.2 AA)

Non-negotiable accessibility verification for all web interfaces (SaaS dashboards, CRM/ERP tables, billing portals, landing pages, and 3D overlays).

---

## Structure & Semantics `[BLOCKER]`

- [ ] Page declares `<html lang="...">`, unique descriptive `<title>`, and semantic landmarks (`<header>`, `<nav>`, `<main>`, `<footer>`).
- [ ] Heading hierarchy is logical (`<h1>` once per page, no skipped heading levels for styling).
- [ ] Actions use `<button type="button|submit">`; navigation uses `<a href>`. Zero click-only `<div>`/`<span>` controls.
- [ ] Data tables use `<table>`, `<thead>`, `<tbody>`, `<th scope="col|row">`, and descriptive captions/labels.
- [ ] Images convey meaningful `alt` text (empty `alt=""` for purely decorative visuals); inline icons use `aria-hidden="true"` or explicit accessible names.

## Keyboard & Focus Management `[BLOCKER]`

- [ ] Entire user journey works using keyboard only (`Tab`, `Shift+Tab`, `Enter`, `Space`, `Arrow` keys, `Escape`).
- [ ] Skip-to-content link present at top of layout.
- [ ] Visible `:focus-visible` indicator meets `>= 3:1` contrast and is never obscured by sticky headers/footers (WCAG 2.2 Focus Not Obscured).
- [ ] Modals, drawers, and popovers trap focus cleanly, close on `Escape`, and **restore focus** to the triggering element on close.
- [ ] Drag-and-drop workflows (e.g., CRM Kanban stages) provide an equivalent single-pointer/keyboard move control (WCAG 2.2 Dragging Movements).

## Color, Contrast, Zoom & Touch `[HIGH]`

- [ ] Text contrast `>= 4.5:1` for normal text and `>= 3:1` for large text (`>= 24px` or `18.66px` bold).
- [ ] UI component boundaries, icons, focus rings, and chart indicators meet `>= 3:1` contrast.
- [ ] Color is **never** the sole carrier of meaning (status badges, form errors, and chart series pair color with text/icon/pattern).
- [ ] Page remains usable at `200%` zoom and `320px` CSS width reflow without horizontal scrolling or clipped controls.
- [ ] Interactive targets meet `>= 24×24px` minimum (target `40–44px` on mobile/primary actions).

## Forms, Live Regions & Motion `[HIGH]`

- [ ] Every input has a programmatically linked `<label htmlFor>` (placeholders are not labels).
- [ ] Validation errors link via `aria-describedby` + `aria-invalid="true"`; form errors announced cleanly.
- [ ] Async status updates, toasts, and upload progress use `aria-live="polite"` (critical alerts `assertive`).
- [ ] `prefers-reduced-motion: reduce` suppresses auto-play carousels, parallax, sweeping camera motion, and non-essential transforms.
- [ ] Complex widgets (3D canvas, interactive charts) provide semantic HTML alternatives and never trap keyboard focus.

## Automated & Manual Audit `[STANDARD]`

- [ ] Zero critical/serious violations from `@axe-core/playwright` / Lighthouse Accessibility audit.
- [ ] Quick manual pass performed with NVDA / VoiceOver on primary form and modal flow.
