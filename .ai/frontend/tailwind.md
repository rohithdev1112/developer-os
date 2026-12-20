# Tailwind CSS Standards (v4 First, v3 Compatible)

> **Scope:** Production conventions for Tailwind CSS v4 (CSS-first `@theme`) and v3 fallback, class composition, safelisting/dynamic class safety, CSS layering, and bundle hygiene.  
> **Companion:** [design-system.md](./design-system.md), [theme.md](./theme.md), [responsive.md](./responsive.md), [components.md](./components.md).

---

## 1. Tailwind CSS v4 CSS-First Configuration

In Tailwind v4, declare design tokens, fonts, breakpoints, and custom utilities directly in CSS (`src/styles/globals.css`) via `@theme` rather than `tailwind.config.js`:

```css
@import "tailwindcss";

@custom-variant dark (&:where(.dark, .dark *));

@theme inline {
  --font-sans: var(--font-inter), ui-sans-serif, system-ui, sans-serif;
  --font-mono: var(--font-jetbrains-mono), ui-monospace, monospace;

  --color-background: var(--background);
  --color-surface: var(--surface);
  --color-surface-subtle: var(--surface-subtle);
  --color-surface-muted: var(--surface-muted);
  --color-foreground: var(--foreground);
  --color-foreground-muted: var(--foreground-muted);
  --color-border: var(--border);
  --color-ring: var(--ring);

  --color-primary: var(--primary);
  --color-primary-hover: var(--primary-hover);
  --color-primary-foreground: var(--primary-foreground);

  --color-success: var(--success);
  --color-success-subtle: var(--success-subtle);
  --color-success-foreground: var(--success-foreground);
  --color-warning: var(--warning);
  --color-warning-subtle: var(--warning-subtle);
  --color-warning-foreground: var(--warning-foreground);
  --color-danger: var(--danger);
  --color-danger-subtle: var(--danger-subtle);
  --color-danger-foreground: var(--danger-foreground);
}
```

- Define actual light/dark values as CSS custom properties under `:root` and `.dark` (see [theme.md](./theme.md)).
- On **Tailwind v3** repositories, mirror the exact same semantic token names under `theme.extend.colors` in `tailwind.config.ts` referencing `hsl(var(--token) / <alpha-value>)` or `oklch(...)` variables.

---

## 2. Dynamic Class Safety (Zero String Interpolation)

Tailwind scans source files statically at build time. **Never** construct class names via dynamic interpolation:

```tsx
// BROKEN: Tailwind purges these classes in production!
<div className={`bg-${color}-500 text-${size}`} />

// CORRECT: explicit static lookup map or cva variant
const TONE_CLASS: Record<Tone, string> = {
  neutral: 'bg-surface-muted text-foreground-muted',
  success: 'bg-success-subtle text-success-foreground',
  danger: 'bg-danger-subtle text-danger-foreground',
};

<div className={TONE_CLASS[tone]} />
```

---

## 3. Class Merging & Formatting

- Always use a single canonical `cn()` utility (`clsx` + `tailwind-merge`) so consumer overrides (`px-6`) cleanly supersede primitive defaults (`px-4`).

```ts
// src/lib/cn.ts
import { clsx, type ClassValue } from 'clsx';
import { twMerge } from 'tailwind-merge';

export function cn(...inputs: ClassValue[]): string {
  return twMerge(clsx(inputs));
}
```

- Configure **Prettier (`prettier-plugin-tailwindcss`)** or Biome/ESLint class sorting so class lists remain deterministic and git diffs stay clean.
- Use **`cva` (`class-variance-authority`)** for any primitive with 2+ visual axes or 3+ variants rather than nested ternary strings.

---

## 4. Layout, Styling & Cascade Discipline

1. **Prefer logical properties for RTL readiness:** `ms-`, `me-`, `ps-`, `pe-`, `text-start`, `text-end` over physical `ml-`/`mr-`/`pl-`/`pr-`/`text-left` in shared UI primitives.
2. **Avoid `@apply` spam:** reserve `@apply` strictly for tiny third-party CSS overrides or base resets. Compose UI via React components + `cva`, not giant semantic CSS files full of `@apply`.
3. **Avoid `!important` (`!`):** resolve specificity conflicts via proper component layers, `tailwind-merge`, or `@layer base` / `@layer components`.
4. **Minimize arbitrary values (`w-[347px]`, `text-[13px]`):** use design-system scale utilities; when a genuinely unique constraint is needed (e.g., CSS grid template tracks), document intent clearly.
5. **Group interactive & accessibility modifiers consistently:** `hover:`, `focus-visible:`, `active:`, `disabled:`, `aria-invalid:`, `data-[state=open]:`, `motion-reduce:`.
6. **Prevent flex/grid text overflow:** pair `truncate` / `break-words` with `min-w-0` on flex/grid children.
7. **Never use `style={{ ... }}` for static values**—reserve inline styles strictly for dynamic runtime geometry (virtualized row `transform: translateY(...)`, progress bar percentage `scaleX(...)`, chart coordinates).

---

## 5. Anti-Patterns (Review Rejections)

- Dynamic class interpolation (`bg-${status}-100`).
- Using raw `dark:bg-slate-900` sprinkled on every element instead of semantic tokens (`bg-surface`).
- Shipping `focus:outline-none` without `focus-visible:ring-2 focus-visible:ring-ring`.
- Creating dozens of `.btn-primary`, `.card-box` classes composed entirely with `@apply`.
- Conflicting utilities concatenated via template strings instead of `cn()` (`px-4 px-2` leaving cascade order bugs).
- Adding Tailwind v3 `@tailwind base;` directives in a v4 project (or mixing v3 config files with v4 `@theme` ambiguously).
