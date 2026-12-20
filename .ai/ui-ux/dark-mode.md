# Dark Mode & Perceptual Theme Inversion Specification

> **Scope:** Elevated luminance surface hierarchy, desaturation/contrast tuning, halation prevention, shadow replacement, zero-FOUC initialization, and asset/chart adaptation for dark themes.  
> **Companion:** [design-tokens.md](./design-tokens.md) · [color-contrast.md](./color-contrast.md)

---

## 1. Core Inversion Rules (`MUST`)

Dark mode is **NOT** `invert(1)` and **NOT** pure `#000000` canvas with `#FFFFFF` text and neon borders.

1. **Avoid pure `#000` background + pure `#FFF` text** for primary reading surfaces (causes harsh halation/bloom on OLED displays and eye strain during long CRM/ERP sessions). Anchor base canvas around **`oklch(13%–16% 0.008–0.012 H)`** and primary text around **`oklch(92%–95% 0.005 H)`**. *(Exception: OLED true-black theme only as an explicit opt-in mode.)*
2. **Communicate elevation through lightness, not drop shadows.** Dark drop shadows disappear against dark canvases. Each elevated layer steps up slightly in perceptual lightness (`L +3% to +5%`) paired with a crisp subtle hairline border (`1px solid oklch(100% 0 0 / 0.08)`):
   - Canvas (recessed): `L: 13%`
   - Surface / Card / Table: `L: 16.5%`
   - Raised / Sticky / Hover: `L: 20%`
   - Overlay / Popover / Modal / Menu: `L: 23.5%`
3. **Desaturate & brighten accents.** Saturated light-mode fills (`brand-600`, `red-600`) vibrate aggressively or fail contrast against dark surfaces. Shift solid interactive accents slightly higher in lightness (`L: 58%–68%`) with modestly lower chroma, or use lightened tinted text (`L: 76%–84%`) on low-opacity dark tinted badge backgrounds (`oklch(L C H / 0.16)`).
4. **Never invert photographs or semantic logos blindly.** Swap monochrome SVG wordmarks via `currentColor`, provide light/dark asset variants when brand artwork requires it, and gently dim overly bright white-background screenshots/illustrations (`brightness(0.92) contrast(1.04)`) only when un-themed.

---

## 2. Production Dark Mode Semantic Token Overrides

```css
/* tokens/semantic-dark.css — overrides Tier 2 only; components stay unchanged */
[data-theme="dark"] {
  color-scheme: dark;

  /* Luminance-stepped surface ramp */
  --color-bg-canvas:           oklch(13.5% 0.008 255);
  --color-bg-surface:          oklch(16.8% 0.009 255);
  --color-bg-surface-subtle:   oklch(19.0% 0.009 255);
  --color-bg-surface-raised:   oklch(20.5% 0.010 255);
  --color-bg-surface-overlay:  oklch(23.5% 0.011 255);
  --color-bg-surface-hover:    oklch(22.0% 0.010 255);
  --color-bg-surface-selected: oklch(26.0% 0.045 258);
  --color-bg-backdrop:         oklch(6% 0.008 255 / 0.68);

  /* Softened ink ramp (prevents OLED halation, preserves >= 4.5:1) */
  --color-text-primary:        oklch(93.5% 0.005 255);
  --color-text-secondary:      oklch(76.0% 0.009 255);
  --color-text-muted:          oklch(65.0% 0.010 255);
  --color-text-disabled:       oklch(48.0% 0.008 255);
  --color-text-on-accent:      oklch(99% 0 0);

  /* Translucent borders adapt smoothly across stepped surfaces */
  --color-border-subtle:       oklch(100% 0 0 / 0.07);
  --color-border-default:      oklch(100% 0 0 / 0.12);
  --color-border-strong:       oklch(100% 0 0 / 0.22);
  --color-border-focus:        oklch(68% 0.165 258);

  /* Adjusted brand accent (crisp, non-vibrating) */
  --color-accent-solid:        oklch(55% 0.175 258);
  --color-accent-hover:        oklch(61% 0.165 258);
  --color-accent-subtle:       oklch(58% 0.16 258 / 0.16);
  --color-accent-text:         oklch(78% 0.12 258);

  /* Semantic status bundles (translucent dark fill + bright legible ink) */
  --color-status-success-bg:     oklch(60% 0.14 152 / 0.16);
  --color-status-success-text:   oklch(80% 0.13 152);
  --color-status-success-border: oklch(65% 0.14 152 / 0.32);
  --color-status-success-solid:  oklch(60% 0.145 152);

  --color-status-warning-bg:     oklch(70% 0.15 78 / 0.16);
  --color-status-warning-text:   oklch(84% 0.13 80);
  --color-status-warning-border: oklch(72% 0.15 78 / 0.32);
  --color-status-warning-solid:  oklch(72% 0.145 78);

  --color-status-danger-bg:      oklch(58% 0.18 25 / 0.16);
  --color-status-danger-text:    oklch(80% 0.14 25);
  --color-status-danger-border:  oklch(62% 0.18 25 / 0.35);
  --color-status-danger-solid:   oklch(58% 0.185 25);

  --color-status-info-bg:        oklch(62% 0.13 235 / 0.16);
  --color-status-info-text:      oklch(82% 0.10 235);
  --color-status-info-border:    oklch(64% 0.13 235 / 0.32);
  --color-status-info-solid:     oklch(60% 0.135 235);

  /* Crisp hairline border + subtle depth shadow */
  --shadow-sm: 0 0 0 1px oklch(100% 0 0 / 0.06), 0 2px 6px oklch(0% 0 0 / 0.35);
  --shadow-md: 0 0 0 1px oklch(100% 0 0 / 0.08), 0 8px 24px oklch(0% 0 0 / 0.45);
  --shadow-lg: 0 0 0 1px oklch(100% 0 0 / 0.10), 0 18px 48px oklch(0% 0 0 / 0.60);
}
```

- Always declare `color-scheme: dark` (and `color-scheme: light` on light) so native scrollbars, `<select>` menus, date pickers, and browser autofill chrome match automatically.

---

## 3. Zero-FOUC Theme Initialization (`MUST`)

Prevent white flash on page load for dark-mode users:
1. Support 3 explicit user choices: **`System` (default)**, **`Light`**, **`Dark`**.
2. Read saved preference (`cookie` for SSR hydration match, or minimal inline blocking `<script>` in `<head>` setting `data-theme` **before** first paint).
3. Use `suppressHydrationWarning` on `<html>` in React/Next.js when the inline script sets `data-theme`.
4. Listen to `window.matchMedia('(prefers-color-scheme: dark)')` live changes when set to `System`.
5. **No slow color crossfade on theme toggle:** Temporarily disable CSS transitions during the 1-frame theme swap so borders, tables, and icons never lag at mismatched intermediate colors.

---

## 4. Charts, Maps & Print Safety

- **Charts:** Bind series strokes, gridlines, axis ticks, and tooltip surfaces to Tier 2 CSS variables — avoid hardcoded `#333` axis lines that vanish in dark mode.
- **PDF & Invoice Print (`@media print`):** Always force light-theme print styling (white background, crisp black ink) regardless of user's active dark theme so printed invoices never burn black toner.
- **Code Blocks:** Use dual syntax themes (light/dark token pair) maintaining `>= 4.5:1` for comments and keywords.

---

## 5. Verification Checklist

- [ ] No pure `#000` canvas / pure `#FFF` text halation on primary reading panes.
- [ ] Popovers/modals visibly separate from underlying cards via stepped luminance + `1px` translucent border.
- [ ] `muted` text, input borders, disabled states, and badges re-verified against **dark** surface tokens (`>= 4.5:1` / `>= 3:1`).
- [ ] Native scrollbars & date pickers follow `color-scheme: dark`.
- [ ] Hard reload in dark mode produces **zero white flash (FOUC)**.
- [ ] `@media print` forces clean light invoice/document output.
