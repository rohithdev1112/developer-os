# Component Architecture Standards

> **Scope:** Component decomposition, API ergonomics, compound/slot patterns, accessibility defaults, styling variants, and anti-bloat discipline for React 19 UI engineering.  
> **Companion:** [react-standards.md](./react-standards.md), [design-system.md](./design-system.md), [accessibility.md](./accessibility.md), [tailwind.md](./tailwind.md).

---

## 1. Component Taxonomy

Classify every component into one of four tiers and respect its responsibilities:

| Tier | Location | Data Fetching | Business Rules | Styling |
|---|---|---|---|---|
| **Primitive** (`Button`, `Input`, `Dialog`) | `components/ui/` | Never | Never | Design tokens + `cva` variants |
| **Pattern / Layout** (`DataTable`, `PageHeader`, `EmptyState`) | `components/` | Never | Generic UI state only | Token-based, responsive |
| **Feature Component** (`InvoiceTable`, `PaymentModal`) | `features/<x>/components/` | Via props / feature query hook | Domain formatting & view rules | Composes Primitives + Patterns |
| **Route Entry** (`page.tsx`, `layout.tsx`) | `app/` | Server Component DAL calls | Auth guard, route param parsing | Shell layout only |

---

## 2. Decomposition & Cohesion Rules

- **Single Responsibility:** A component should have one clear reason to change. Extract sub-components when a file exceeds ~250 lines, mixes unrelated concerns (e.g., filtering + table rendering + modal editing + export CSV), or exceeds 3 levels of conditional JSX nesting.
- **No Premature Fragmentation:** Do not split a cohesive 60-line component into five single-use micro-files that bounce readers across tabs without adding reuse or clarity.
- **Keep presentational logic decoupled from fetching.** Pass plain typed data into display components (`InvoiceSummaryCard({ invoice })`) so they are trivial to render in Server Components, Storybook, and unit tests.
- **Prefer explicit variants over boolean prop soup.**

```tsx
// Bad: invalid combinations like isPrimary + isDanger + isGhost
<Button isPrimary isOutline isDanger isSmall />

// Good: explicit discriminated variants via class-variance-authority (cva)
<Button variant="destructive" size="sm" />
```

---

## 3. Composition Patterns

### 3.1 Compound Components (Preferred for Multi-Part UI)
Use compound components (`Card.Header`, `Dialog.Trigger`, `Dialog.Content`, `Tabs.List`) instead of giant configuration objects (`<Card title="..." subtitle="..." footer="..." leftIcon={...} />`).

- Share coordination state through a narrow internal Context with a guard hook.
- Support accessible relationships automatically (`aria-labelledby`, `aria-describedby`, `aria-controls`, focus trapping) via battle-tested headless primitives (**Radix UI** / **React Aria** / **Base UI**). Never hand-roll complex overlays, comboboxes, menus, or roving-tabindex widgets from scratch.

### 3.2 Slot / `asChild` Pattern
When a button, menu item, or card needs to render as a Next.js `<Link>` or custom element while preserving styles and behavior, use the `asChild` (`Slot`) pattern instead of wrapping `<button><Link>...</Link></button>` (which produces invalid nested interactive HTML).

```tsx
<Button asChild variant="secondary">
  <Link href="/invoices/new">New invoice</Link>
</Button>
```

### 3.3 Render Props & Virtualized Rows
Use render props only when the parent controls layout/virtualization/data plumbing while the caller controls item markup (e.g., `<DataTable columns={columns} data={rows} />` with TanStack Table).

---

## 4. Prop API Design Standards

1. **Extend native HTML attributes** on primitives (`ComponentProps<'button'>`) so `id`, `aria-*`, `data-*`, and `ref` work seamlessly.
2. **Pass `className` last through `cn()`** (`clsx` + `tailwind-merge`) on primitives for controlled layout overrides (`mt-4`, `w-full`) without breaking base styling.
3. **Never leak styling internals** like raw Tailwind strings (`headerClassName`, `iconColor="red"`) across feature boundaries—prefer semantic variants (`tone="danger"`).
4. **Minimize optional callback traps:** prefix event callbacks consistently with `on` (`onOpenChange`, `onSelect`, `onSubmitSuccess`).
5. **Accept `readonly` arrays/objects** in props when components must not mutate input collections.
6. **Avoid default props hiding missing domain data:** render an explicit empty/fallback UI state (`—`, `EmptyState`) instead of silently substituting fake strings.

---

## 5. `cva` Variant Standard

```tsx
import { cva, type VariantProps } from 'class-variance-authority';
import type { ComponentProps } from 'react';
import { cn } from '@/lib/cn';

const badgeVariants = cva(
  'inline-flex items-center rounded-md border px-2 py-0.5 text-xs font-medium transition-colors',
  {
    variants: {
      tone: {
        neutral: 'border-border bg-surface-muted text-foreground-muted',
        success: 'border-success/25 bg-success-subtle text-success-foreground',
        warning: 'border-warning/25 bg-warning-subtle text-warning-foreground',
        danger: 'border-danger/25 bg-danger-subtle text-danger-foreground',
        info: 'border-info/25 bg-info-subtle text-info-foreground',
      },
    },
    defaultVariants: {
      tone: 'neutral',
    },
  },
);

export type BadgeProps = ComponentProps<'span'> & VariantProps<typeof badgeVariants>;

export function Badge({ tone, className, ...props }: BadgeProps) {
  return <span className={cn(badgeVariants({ tone }), className)} {...props} />;
}
```

---

## 6. Reliability & Edge-Case Readiness

Every non-trivial feature component must cleanly handle:
- **Long text / localization:** truncation or wrapping (`min-w-0` inside flex/grid parents), no fixed widths overflowing at 200% zoom.
- **Extreme counts:** 0 items, 1 item, 10,000 items (virtualize/paginate).
- **Missing optional fields:** null-safe formatting with clear placeholder semantics.
- **Keyboard & focus:** predictable tab order, visible `:focus-visible` ring, Escape closes overlays, focus restored to trigger on close.
- **SSR / Hydration safety:** identical markup on server and client initial render; never read `window`, `Date.now()`, `Math.random()`, or `localStorage` directly during render.
- **Explicit data-state coverage:** loading, empty, error, partial/stale, and success states ([loading-empty-states.md](./loading-empty-states.md)).

---

## 7. Anti-Patterns (Review Rejections)

- Custom hand-rolled modals, dropdowns, date pickers, or tooltips missing focus trap, Escape handling, or ARIA roles.
- Nested interactive elements (`<button>` inside `<a>`, `<a>` inside `<button>`, clickable `<div>` with `onClick` instead of `<button>`).
- God components accepting 15+ props and branching across unrelated modes.
- Declaring sub-components inside render functions.
- Hardcoding raw hex colors or ad-hoc pixel spacing inside primitives instead of design tokens.
