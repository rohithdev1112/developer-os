# Rule: Tailwind CSS & Styling Standards

> **Scope:** Tailwind CSS (v4 CSS-first preferred, v3 compatible), design tokens, responsive layouts, dark mode, and motion styling.  
> **Companion:** [../frontend/tailwind.md](../frontend/tailwind.md), [../skills/emilkowalski-skills.md](../skills/emilkowalski-skills.md), [../skills/ui-ux-pro-max-skills.md](../skills/ui-ux-pro-max-skills.md).

---

## 1. Design Token Architecture (`MUST`)

- **Semantic tokens over raw palette classes:** Use `bg-background`, `bg-card`, `text-foreground`, `text-muted-foreground`, `border-border`, `text-primary`, `bg-destructive` rather than hard-coding `bg-gray-900` / `text-slate-500` across features.
- **Centralize theme tokens:** Define light/dark CSS variables once in `globals.css` (`@theme` in Tailwind v4) so white-label branding and dark mode stay consistent.
- **Class merging:** Always combine conditional classes with a typed `cn()` helper (`clsx` + `tailwind-merge`).
- **Component variants:** Use `class-variance-authority` (`cva`) for reusable primitives (buttons, badges, inputs, alerts) instead of sprawling ternary chains.

---

## 2. DO / DON'T Matrix

| Concern | DO | DON'T |
|---|---|---|
| Dynamic classes | Lookup complete static class names in a `Record` map | Interpolate partial classes (`bg-${color}-500` — purged in build!) |
| Arbitrary values | Use theme scale (`p-4`, `gap-6`, `rounded-lg`, `text-sm`) | Scatter magic pixel values (`mt-[13px]`, `text-[15px]`, `w-[347px]`) |
| Responsive design | Mobile-first breakpoints (`grid-cols-1 md:grid-cols-2 lg:grid-cols-4`) | Desktop-first hacks or fixed `min-w-[1200px]` containers |
| Focus & keyboard | Visible `focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-2` | `outline-none` with no replacement focus indicator (WCAG fail) |
| Motion & GPU | Animate `transform` and `opacity` only; add `motion-reduce:transition-none` / `motion-reduce:animate-none` | Animate `width`, `height`, `top`, `left`, `margin`, or `filter: blur()` on scroll |
| Contrast | Meet WCAG 2.2 AA (`>= 4.5:1` body text, `>= 3:1` large text & UI borders) | Low-contrast `text-zinc-400` on white for body/form labels |
| Tables & numbers | Use `tabular-nums` for prices, totals, ledger balances, dates, KPIs | Proportional numerals causing jittering/misaligned currency columns |
| Specificity | Use Tailwind utilities and component primitives | Scatter `!important` (`!p-0`) overrides across feature code |

---

## 3. Touch, Layout & Overflow Discipline

- Minimum interactive hit target: `44x44px` on touch/mobile (`min-h-11 min-w-11` or padded hit area).
- Prevent horizontal overflow on `320px–390px` viewports; wrap wide ERP/CRM tables in `overflow-x-auto` with sticky leading ID column where appropriate.
- Respect logical properties (`ms-`, `me-`, `ps-`, `pe-`, `text-start`, `text-end`) in apps that may require RTL localization.
- Use `dvh` (`min-h-dvh`) rather than `h-screen` for full-height mobile layouts to avoid iOS Safari address-bar clipping.

---

## 4. Verification Gate
- Verify light and dark modes (if supported) against WCAG AA contrast.
- Verify responsive layouts at `375px`, `768px`, `1280px`, and `1440px` with zero horizontal page scroll.
- Verify `prefers-reduced-motion: reduce` disables non-essential animation.
- Run Prettier with `prettier-plugin-tailwindcss` for deterministic class ordering.
