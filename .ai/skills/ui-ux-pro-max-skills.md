# UI UX Pro Max Skills Integration Guide (Design Systems & Enterprise UX)

> **Scope:** Visual systems, typography scales, color architecture, responsive SaaS/CRM/ERP/Billing workspaces, and high-conversion marketing/landing pages.  
> **Companion:** [../rules/tailwind.md](../rules/tailwind.md), [../rules/react.md](../rules/react.md), [emilkowalski-skills.md](./emilkowalski-skills.md).

---

## 1. Visual Hierarchy & Design System Rules (`MUST`)

- **Intentional token palette:** 1 primary brand accent, neutral surface ramp (`background`, `surface`, `elevated`, `border`), and semantic status colors (`success`, `warning`, `destructive`, `info`). Never scatter arbitrary rainbow accents.
- **Typography discipline:**
  - Load at most 2 font families (`next/font` self-hosted).
  - Clear scale: display/H1 (`tracking-tight`), section headings, body (`14px–16px`, `leading-relaxed`), micro labels (`12px` minimum — avoid illegible `10px` body copy).
  - Mandatory `tabular-nums` on financial figures, invoice totals, KPI counters, table columns, and timestamps.
- **Density calibration:**
  - **CRM / ERP / Billing:** High-signal, scannable density — crisp row heights (`36–44px`), sticky table headers, inline status badges, keyboard shortcuts (`/` search, `Esc` close), bulk actions, clear empty states with primary CTA.
  - **Landing Pages / Business Sites:** Generous vertical rhythm, strong above-the-fold value prop + primary CTA, authentic social proof/specs, zero cluttered card soup.
- **Contrast & Accessibility (WCAG 2.2 AA):** `>= 4.5:1` for body/input text, `>= 3:1` for large text and interactive control borders, never communicate status by color alone (pair color + icon/label).

---

## 2. Anti-Patterns ("AI Slop" Prevention — `MUST NOT`)

- Purple/neon gradient slop on generic dark cards with glowing borders for serious B2B SaaS/ERP/Finance apps.
- Low-contrast placeholder-only forms (missing visible `<label>`s).
- Fake hardcoded chart data or meaningless vanity KPIs in production components.
- Walls of equal-weight cards without visual hierarchy or primary action clarity.
- Hiding critical destructive actions (Void Invoice, Delete Tenant, Refund) without clear confirmation UX naming the affected entity and consequences.
- Desktop-only layouts that clip or overflow at `375px` mobile width.

---

## 3. UI Verification Checklist
- [ ] All 4 states designed & built: `loading` (layout-matched skeleton), `empty` (guided CTA), `error` (clear recovery), `success`.
- [ ] Light & dark themes verified (if app supports both) with WCAG AA contrast.
- [ ] Checked at `375px`, `768px`, `1280px`, `1440px` — zero horizontal overflow, clean wrapping.
- [ ] Full keyboard navigation works (`Tab`, `Shift+Tab`, `Enter`, `Space`, `Escape`, arrow keys in menus).
- [ ] Financial numbers right-aligned with `tabular-nums` and explicit currency codes/symbols.
