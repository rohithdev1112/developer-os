# Design System Standards

> **Scope:** Semantic design-token architecture, primitive library governance, spacing/typography/elevation scales, density, and cross-team contribution rules for scalable web applications.  
> **Companion:** [tailwind.md](./tailwind.md), [theme.md](./theme.md), [components.md](./components.md), [icons.md](./icons.md), [accessibility.md](./accessibility.md).

---

## 1. Three-Tier Token Architecture

Separate raw palette values from UI intent so rebranding, dark mode, and high-contrast themes never require editing component JSX:

```text
Tier 1: Primitive Tokens   (--color-slate-900, --color-blue-600)    [Raw palette — internal only]
Tier 2: Semantic Tokens    (--surface, --foreground, --danger)      [UI intent — used by components]
Tier 3: Component Tokens   (--button-bg, --input-ring)              [Only when a component diverges]
```

**Rule:** Application and feature components consume **Tier 2 semantic tokens only**—never raw palette names like `bg-blue-600` or hardcoded hex values like `#1e40af` for surface, text, border, or status roles.

---

## 2. Core Semantic Token Inventory

| Category | Required Tokens |
|---|---|
| **Surfaces** | `background`, `surface`, `surface-subtle`, `surface-muted`, `surface-elevated` (overlays/menus) |
| **Text / Foreground** | `foreground`, `foreground-muted`, `foreground-subtle`, `foreground-inverse` |
| **Borders & Focus** | `border`, `border-strong`, `ring` (focus indicator) |
| **Brand** | `primary`, `primary-hover`, `primary-foreground`, `primary-subtle` |
| **Status / Feedback** | `success`, `warning`, `danger`, `info` (each with `-subtle` background and `-foreground` accessible text token) |

Verify every `foreground` / `background` token pairing meets **WCAG 2.2 AA (>= 4.5:1 text, >= 3:1 UI/focus)** in **both** light and dark themes automatically via token checks or contrast tests.

---

## 3. Typography, Spacing & Radius Scales

- **Font Loading:** use `next/font/google` or `next/font/local` with `display: 'swap'`, explicit weights (subset to `latin`), and CSS variables mapped into Tailwind `--font-sans` / `--font-mono`. Never load render-blocking external font `<link>` stylesheets.
- **Type Scale:** define cohesive semantic steps (`text-xs` 12px for metadata/badges only, `text-sm` 14px dense app UI default, `text-base` 16px marketing/body reading, `text-lg`–`text-4xl` headings with tighter tracking `-0.02em` and proportional line height). Enforce `tabular-nums` on **all** monetary figures, KPI counters, dates, and table numeric columns so values align cleanly.
- **Spacing Scale:** adhere strictly to the 4px base grid (`4, 8, 12, 16, 20, 24, 32, 40, 48, 64`). Avoid arbitrary magic numbers like `mt-[13px]` or `gap-[7px]`.
- **Border Radius:** keep a restrained concentric radius scale (`sm` inputs/badges, `md` buttons/menus, `lg` cards/dialogs, `full` avatars/pills). Inner radius = outer radius − padding.
- **Elevation & Depth:** prefer crisp `1px` borders + subtle shadows over heavy nested drop shadows. Define explicit `z-index` tokens (avoid `z-[9999]` wars):

| Layer | Token / Value |
|---|---|
| Base content | `0` |
| Sticky headers / toolbars | `20` |
| Dropdowns / popovers | `40` |
| Drawers / backdrops | `50` |
| Modal dialogs | `60` |
| Toasts / notifications | `70` |
| Tooltips | `80` |

---

## 4. Primitive Library Governance

- Build core primitives (`components/ui/`) on top of accessible headless libraries (**Radix UI** / **React Aria** / **Base UI**) owned in-repo (shadcn/ui pattern) rather than locking into rigid, un-stylable monolithic component suites.
- Keep `components/ui/` **strictly domain-agnostic**. If a change introduces terms like "Invoice", "Tenant", or "Lead", it belongs in `src/features/`.
- Document every variant, size, interactive state (`default`, `hover`, `active`, `focus-visible`, `disabled`, `loading`, `error`), and keyboard behavior before marking a primitive stable.

---

## 5. Density & Readability Modes

- **SaaS / ERP / CRM / Billing workspaces:** compact-comfortable density (`14px` base text, `36px–40px` control heights, `40px–48px` table rows, crisp right-aligned `tabular-nums` columns).
- **Marketing / editorial surfaces:** generous whitespace, `16px–18px` body text, `max-w-prose` (`60ch–72ch`) reading line length, fluid clamp display headings.

---

## 6. Anti-Patterns (Review Rejections)

- Hardcoding hex/RGB values (`text-[#333]`, `bg-[#f5f5f5]`) or raw palette classes inside feature components.
- Arbitrary `z-[999]` / `z-[9999]` stacking hacks.
- Mixing inconsistent button heights, radii, or icon stroke weights across adjacent panels.
- Proportional (non-tabular) numerals in financial tables causing jittery columns.
- Forking a primitive (`ButtonV2.tsx`, `NewModal.tsx`) instead of extending the canonical primitive with a proper variant.
