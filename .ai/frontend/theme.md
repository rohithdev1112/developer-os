# Theme & Color Mode Standards

> **Scope:** Zero-flash light/dark/system theming, OKLCH/CSS-variable color tokens, multi-brand white-label safety, high-contrast support, and SSR hydration discipline.  
> **Companion:** [design-system.md](./design-system.md), [tailwind.md](./tailwind.md), [accessibility.md](./accessibility.md), [security-frontend.md](./security-frontend.md).

---

## 1. Architecture: CSS Variables + Zero-FOUC Initialization

1. **Drive all themes via semantic CSS custom properties** toggled by a single root attribute/class (e.g., `.dark` on `<html>`). Components must remain theme-agnostic—never branch JSX on `isDark` except for non-CSS assets (logo variants, third-party canvas/map/chart libraries).
2. **Prevent Flash of Unstyled Content (FOUC):** use `next-themes` (configured with `attribute="class"`, `defaultTheme="system"`, `enableSystem`, `disableTransitionOnChange`) paired with `<html lang="en" suppressHydrationWarning>` on the root layout **only**.
   - **CSP Compatibility:** if enforcing strict nonce-based CSP, pass the server-generated `nonce` prop to `<ThemeProvider nonce={nonce}>` so the inline pre-hydration script executes cleanly without `'unsafe-inline'`.
3. **Disable CSS transitions during theme switch** (`disableTransitionOnChange`) so surfaces, borders, and text flip instantaneously without muddy staggered color fades.

---

## 2. Token Definition Standard (Light & Dark)

Define perceptually balanced palettes using **OKLCH** (or HSL fallback for older targets). Dark mode is **not** an automatic inversion of light mode:
- Avoid pure `#000000` background with pure `#FFFFFF` text on dense productivity apps (excessive halation); prefer deep slate/neutral surfaces (`oklch(0.145 0.015 260)`) and soft off-white ink (`oklch(0.95 0.008 260)`).
- Establish elevation in dark mode via **progressive surface lightness + subtle borders**, not dark drop shadows (shadows disappear on dark backgrounds).
- Desaturate vibrant status accents slightly in dark mode so they stay legible and avoid eye strain while preserving >= 4.5:1 foreground contrast.

```css
:root {
  color-scheme: light;
  --background: oklch(0.985 0.003 260);
  --surface: oklch(1 0 0);
  --surface-subtle: oklch(0.965 0.005 260);
  --surface-muted: oklch(0.935 0.008 260);
  --foreground: oklch(0.19 0.018 260);
  --foreground-muted: oklch(0.45 0.018 260);
  --border: oklch(0.89 0.01 260);
  --ring: oklch(0.54 0.19 260);

  --primary: oklch(0.49 0.2 260);
  --primary-hover: oklch(0.43 0.2 260);
  --primary-foreground: oklch(0.99 0 0);

  --danger: oklch(0.52 0.21 25);
  --danger-subtle: oklch(0.96 0.025 25);
  --danger-foreground: oklch(0.40 0.17 25);
}

.dark {
  color-scheme: dark;
  --background: oklch(0.145 0.015 260);
  --surface: oklch(0.185 0.016 260);
  --surface-subtle: oklch(0.22 0.016 260);
  --surface-muted: oklch(0.26 0.018 260);
  --foreground: oklch(0.95 0.008 260);
  --foreground-muted: oklch(0.72 0.014 260);
  --border: oklch(0.29 0.016 260);
  --ring: oklch(0.68 0.17 260);

  --primary: oklch(0.66 0.17 260);
  --primary-hover: oklch(0.72 0.16 260);
  --primary-foreground: oklch(0.14 0.015 260);

  --danger: oklch(0.68 0.19 25);
  --danger-subtle: oklch(0.24 0.06 25);
  --danger-foreground: oklch(0.86 0.11 25);
}
```

- Always set `color-scheme: light;` / `color-scheme: dark;` so native scrollbars, form controls, autofill styles, and date pickers match the active theme.

---

## 3. Hydration-Safe Theme Switcher

Never render theme-dependent icon/label directly during SSR—mount-guard or rely on CSS-toggled icons (`dark:hidden` / `hidden dark:block`) to eliminate hydration warnings:

- Prefer CSS visibility (`<Sun className="dark:hidden" /><Moon className="hidden dark:block" />`) for zero flicker and zero extra client effect.
- Always offer all three modes: **Light**, **Dark**, **System**.
- Ensure the toggle button has an accessible name reflecting its current action/state.

---

## 4. Multi-Tenant / White-Label Theming Security

If tenants can customize brand primary color:
- **Validate colors strictly** with a hex/OKLCH allowlist regex on the server (`/^#[0-9a-fA-F]{6}$/`) before injecting into CSS variables—never inject raw tenant strings into `<style>` tags (CSS injection / data exfiltration risk).
- Compute or verify accessible contrast for `primary-foreground` (white vs dark ink) automatically so tenants cannot accidentally produce unreadable buttons.

---

## 5. Print & High-Contrast Support

- Provide clean `@media print` overrides (force light background, dark text, hide navigation chrome/toasts, avoid breaking table rows mid-page with `break-inside: avoid`) for invoice, receipt, and report views.
- Verify interactive borders and focus indicators remain visible under `@media (forced-colors: active)`.

---

## 6. Anti-Patterns (Review Rejections)

- Putting `suppressHydrationWarning` on arbitrary components instead of strictly `<html>`.
- Rendering a theme switcher that causes a white flash on dark-mode page load.
- Hardcoding `dark:bg-black` / `bg-white` across dozens of components instead of semantic tokens.
- Forgetting `color-scheme: dark`, leaving blinding white native scrollbars/selects in dark mode.
- Injecting unvalidated tenant theme strings directly into inline `<style>` elements.
- Skipping dark-mode contrast verification (low-contrast muted text like gray-600 on slate-900).
