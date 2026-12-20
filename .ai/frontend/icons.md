# Iconography & SVG Standards

> **Scope:** Consistent icon library governance, accessibility semantics, SVG optimization, security hygiene, tree-shaking, and sizing/stroke discipline.  
> **Companion:** [design-system.md](./design-system.md), [accessibility.md](./accessibility.md), [security-frontend.md](./security-frontend.md), [performance.md](./performance.md).

---

## 1. Single Icon Library Rule

- Standardize on **one** primary icon family per repository (default: **`lucide-react`**). Never mix Lucide, Heroicons, Font Awesome, and Material Icons in the same product—inconsistent stroke weights and optical grids degrade visual polish immediately.
- Import **named icons individually** (`import { Plus, Trash2 } from 'lucide-react';`) and enable `experimental.optimizePackageImports: ['lucide-react']` in `next.config.ts` so dev HMR and production bundles stay fast and tree-shaken.
- Never import `* as Icons from 'lucide-react'` for dynamic lookup (pulls thousands of icons into the client bundle!). Build a small explicit allowlisted map instead:

```ts
import { CheckCircle2, AlertTriangle, XCircle, Info, type LucideIcon } from 'lucide-react';

const STATUS_ICON = {
  success: CheckCircle2,
  warning: AlertTriangle,
  danger: XCircle,
  info: Info,
} as const satisfies Record<string, LucideIcon>;
```

---

## 2. Sizing, Alignment & Visual Consistency

| Context | Size (`className`) | Notes |
|---|---|---|
| Inline with `text-xs` / badges | `size-3.5` (14px) | Keep subtle and aligned |
| Buttons, menu items, table actions (`text-sm`) | `size-4` (16px) | `shrink-0` to prevent flex squishing |
| Empty states / section callouts | `size-6`–`size-10` | Muted tone (`text-foreground-muted`) |

- Inherit color via **`currentColor`** (do not hardcode hex `stroke="#333"` inside icons).
- Maintain consistent `strokeWidth` (default `1.75` or `2` across the entire app).
- Always pair icons inside flex buttons/rows with `shrink-0` so long text cannot compress an icon horizontally.
- Align standalone icon buttons with proper hit area (minimum 24×24 px WCAG 2.2 target; 40–44 px on touch).

---

## 3. Accessibility Semantics

- **Decorative icons** (paired with visible text label, e.g., `<Plus /> New invoice`): **must** carry `aria-hidden="true"` (and `focusable="false"` for legacy safety).
- **Icon-only interactive controls** (e.g., close X, row menu ellipsis, trash button): the wrapping `<button>` or `<Link>` **must** carry an explicit accessible label (`aria-label="Close dialog"`), and the `<svg>` inside must carry `aria-hidden="true"`.
- **Standalone meaningful status icons** (no adjacent text): give an explicit `<span className="sr-only">Verified</span>` or `role="img" aria-label="Verified"`.

---

## 4. Custom Brand SVGs & Security Hygiene

- Optimize custom brand marks and illustrations through SVGO before committing (remove editor metadata, XML comments, unused defs, inline `<style>`, fixed dimensions when responsive via `viewBox`).
- **SVG XSS Protection:** never inline **user-uploaded or third-party untrusted SVGs** via React components or `dangerouslySetInnerHTML`—SVGs can execute `<script>` and `onload` handlers. Serve untrusted/uploaded SVGs as `<img>` (which isolates script execution in modern browsers) or rasterize them server-side, always with `Content-Disposition: attachment` for downloads.
- Prefix internal `<defs>` / `<linearGradient>` / `<clipPath>` IDs uniquely (or use React `useId()`) when custom inline SVGs render multiple times on one page so ID collisions never break rendering.
- Keep large multi-path marketing illustrations (> 10 KB) as external optimized images/assets (`public/` or CDN) rather than bloating JS bundles with inline JSX SVG trees.

---

## 5. Anti-Patterns (Review Rejections)

- Dynamic wildcard icon imports (`import * as Icons from 'lucide-react'`).
- Icon-only buttons lacking `aria-label`.
- Mixing multiple icon families with clashing corner radii and stroke widths.
- Using raw emoji characters as functional UI icons (inconsistent rendering across OS/screen readers).
- Inlining untrusted/user-supplied SVG markup or oversized 50 KB SVG illustrations directly into TSX components.
- Forgetting `shrink-0` on icons inside flex containers with dynamic text.
