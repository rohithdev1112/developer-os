# UI UX Pro Max Skills Adapter

> **Source ID:** `ui-ux-pro-max` | **Env Var:** `UI_UX_PRO_MAX_SKILLS_PATH` | **Vendor Policy:** Reference only — do NOT copy external skill files into `developer-os`.

## Binding Constraints When Using UI UX Pro Max Skills

1. **Always load first:** [../../ui-ux/README.md](../../ui-ux/README.md), [../../ui-ux/design-tokens.md](../../ui-ux/design-tokens.md), [../../ui-ux/color-contrast.md](../../ui-ux/color-contrast.md), and [../../ui-ux/accessibility-wcag.md](../../ui-ux/accessibility-wcag.md).
2. **Token Architecture:** Map visual palettes and typography into the 3-tier semantic token system (Primitive → Semantic → Component) supporting light/dark OKLCH inversion.
3. **Enterprise Calibration:** For CRM/ERP/Billing apps enforce `tabular-nums`, compact density options, explicit currency codes, and destructive `AlertDialog` confirmations — prioritize clarity over decorative flair.
4. **Accessibility & Performance:** Enforce WCAG 2.2 AA contrast (≥ 4.5:1 text), keyboard reachability, 4 explicit UI states, and Core Web Vitals budgets (LCP/INP/CLS) on marketing/landing pages.
5. **Security:** Never inject untrusted SVGs or inline scripts to achieve visual effects.

## Fallback When Clone Is Unavailable

Use [../../ui-ux/design-tokens.md](../../ui-ux/design-tokens.md), [../../ui-ux/crm-erp-dashboard-ux.md](../../ui-ux/crm-erp-dashboard-ux.md), and [../../ui-ux/landing-page-conversion.md](../../ui-ux/landing-page-conversion.md).
