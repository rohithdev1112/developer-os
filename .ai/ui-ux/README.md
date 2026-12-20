# UI/UX Engineering Specifications

> **Scope:** Production-grade visual systems, interaction craft, enterprise workspace UX (CRM, ERP, Billing), conversion-focused landing pages, accessibility, and multi-theme token architecture for web applications.  
> **Standard:** Staff / Principal Product Designer & Frontend Engineer. Zero AI slop, zero inaccessible controls, zero uncalibrated motion.  
> **Integration:** [Emilkowalski Motion Skills](../skills/emilkowalski-skills.md) · [UI UX Pro Max Skills](../skills/ui-ux-pro-max-skills.md) · [AGENTS.md](../../AGENTS.md)

---

## 1. Document Index

| File | Domain | Primary Use Case |
|---|---|---|
| [design-tokens.md](./design-tokens.md) | 3-tier semantic token architecture | Setting up CSS variables, Tailwind `@theme`, W3C DTCG JSON, Figma sync |
| [typography.md](./typography.md) | Modular scale, optical tracking, numeric figures | Font loading, hierarchy, `tabular-nums`, line length & rhythm |
| [color-contrast.md](./color-contrast.md) | OKLCH palettes, WCAG 2.2 AA & APCA | Contrast verification, semantic status ramps, color-blind safety |
| [spacing-grid.md](./spacing-grid.md) | 4px/8px grid, fluid gutters, z-index & radius | Layout rhythm, enterprise density modes, elevation layers |
| [motion-microinteractions.md](./motion-microinteractions.md) | Physics-based, GPU-composited motion | Drawers, toasts, popovers, springs, easing, reduced motion |
| [components-anatomy.md](./components-anatomy.md) | Interactive component specs & state matrices | Buttons, inputs, dialogs, sheets, menus, badges, tooltips |
| [forms-ux.md](./forms-ux.md) | Validation, layout, multi-step & error recovery | Enterprise CRUD forms, inline editing, dirty state, keyboard flow |
| [data-tables-grids.md](./data-tables-grids.md) | High-density tables, virtualization, bulk ops | CRM/ERP/ledger grids, sticky columns, sorting, filtering, exports |
| [crm-erp-dashboard-ux.md](./crm-erp-dashboard-ux.md) | Operational workspace architecture | Command palette, KPIs, drill-downs, saved views, activity feeds |
| [billing-invoice-ux.md](./billing-invoice-ux.md) | Financial clarity & trust patterns | Invoices, tax breakdowns, dunning, idempotent payments, refunds |
| [landing-page-conversion.md](./landing-page-conversion.md) | Editorial hierarchy & conversion engineering | Above-the-fold clarity, social proof, pricing tables, LCP safety |
| [accessibility-wcag.md](./accessibility-wcag.md) | WCAG 2.2 AA compliance specification | Focus management, ARIA contracts, keyboard patterns, screen readers |
| [responsive-design.md](./responsive-design.md) | Breakpoints, container queries, touch targets | `375px` to ultra-wide adaptation, table fallbacks, fluid typography |
| [dark-mode.md](./dark-mode.md) | Perceptual dark-theme token inversion | Elevation via luminance, halation mitigation, zero flash on boot |
| [ux-states.md](./ux-states.md) | Explicit 4-state UI contract | Loading skeletons, empty CTAs, actionable errors, optimistic success |

---

## 2. Core Non-Negotiable Rules (`MUST`)

1. **Token-driven styling only.** Components consume semantic (`--color-bg-surface`) or component tokens — never raw hex codes or primitive ramp values (`--color-slate-200`).
2. **All four UI states implemented.** Every asynchronous view or mutation handles `loading`, `empty`, `error`, and `success` explicitly per [ux-states.md](./ux-states.md).
3. **WCAG 2.2 AA minimum.** `>= 4.5:1` for normal text, `>= 3:1` for large text and non-text UI boundaries, visible focus rings (`>= 3:1`), and full keyboard operability. Never encode meaning by color alone.
4. **Numeric & financial precision.** Right-align tabular monetary/quantity columns with `font-variant-numeric: tabular-nums`, explicit ISO 4217 currency or unit labels, and zero IEEE-754 display drift.
5. **GPU-composited, interruptible motion.** Animate `transform`, `opacity`, and sparingly `clip-path`. Honor `prefers-reduced-motion: reduce` globally.
6. **Zero horizontal overflow at `375px`.** Data tables scroll inside bounded containers; navigation collapses deterministically; touch targets meet `>= 44x44px` on coarse pointers.
7. **Anti-slop discipline.** No arbitrary neon gradients, no card soup with equal visual weight, no placeholder-only inputs, no fake telemetry in production code.

---

## 3. Product Surface Calibration Matrix

| Dimension | Enterprise SaaS (CRM / ERP / Billing) | Marketing / Business Website |
|---|---|---|
| **Density** | Compact–Default (`36–44px` rows, `13–14px` body) | Spacious (`16–18px` body, generous section rhythm) |
| **Motion tone** | Crisp, functional, zero fatigue (`120–240ms`) | Editorial, tactile, scroll-linked reveals (`250–600ms`) |
| **Accent budget** | 1 primary accent; neutrals carry 90%+ of pixels | 1 primary + optional restrained secondary highlight |
| **Typography** | UI grotesk + optional mono for IDs/codes | Display/serif or crisp grotesk + clean body sans |
| **Primary CTA** | Single dominant action per viewport/toolbar | Clear above-the-fold CTA + risk-reversal microcopy |
| **Color mode** | Light default, full dark mode parity | Brand-aligned (light or intentional dark editorial) |

---

## 4. Review Gate Checklist

Before approving any UI PR:
- [ ] Zero raw hex/rgb literals outside the primitive token layer.
- [ ] Verified at `375px`, `768px`, `1280px`, `1440px` in light and dark themes (where enabled).
- [ ] Keyboard walkthrough completed (`Tab`, `Shift+Tab`, `Enter`, `Space`, `Escape`, arrow keys, `/` search).
- [ ] Screen reader announcement verified for dynamic updates (toasts, form errors, loading completion, sort changes).
- [ ] CLS `<= 0.1`, LCP element never gated on JS entrance opacity, animations smooth at 60fps.
- [ ] Destructive actions state entity name, impact, and recovery semantics explicitly.
