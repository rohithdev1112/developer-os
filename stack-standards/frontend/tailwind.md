# Tailwind CSS Standard (v4 First, v3 Compatible)

> **Base Contract:** Inherits [base-contract.md](../../.ai/standards/base-contract.md) and [Standards Index](../../.ai/standards/README.md).  
> **Canonical Module 3 References:** [frontend/tailwind.md](../../.ai/frontend/tailwind.md), [design-system.md](../../.ai/frontend/design-system.md), [theme.md](../../.ai/frontend/theme.md), [responsive.md](../../.ai/frontend/responsive.md), [rules/tailwind.md](../../.ai/rules/tailwind.md), [ui-ux/design-tokens.md](../../.ai/ui-ux/design-tokens.md), [ui-ux/color-contrast.md](../../.ai/ui-ux/color-contrast.md), [ui-ux/dark-mode.md](../../.ai/ui-ux/dark-mode.md).  
> **Scope:** Operational execution blueprint for Tailwind CSS v4 CSS-first `@theme` architecture (with v3 parity rules), semantic design tokens, variant composition, RTL logical utilities, contrast/accessibility, and CSS bundle hygiene.

---

## 1. Folder Structure

```text
src/
├── styles/
│   ├── globals.css               # Single Tailwind v4 entry: @import, @custom-variant, @theme, :root/.dark
│   └── vendor-overrides.css      # Minimal isolated third-party CSS overrides (optional)
├── lib/
│   └── cn.ts                     # Canonical clsx + tailwind-merge composition helper
├── components/
│   └── ui/                       # Design system primitives using cva + semantic tokens
└── features/<domain>/
    └── components/               # Feature UI consuming primitives & tokens only
```

- Tailwind v4 projects `MUST` declare tokens and `@custom-variant` rules in `src/styles/globals.css` rather than legacy `tailwind.config.js`. Mixing v3 directives (`@tailwind base`) with v4 `@theme` `MUST NOT` occur.
- Tailwind v3 repositories `MUST` mirror the exact same semantic token names in `tailwind.config.ts` referencing CSS custom properties.
- Exactly one canonical `cn()` helper `MUST` exist at `src/lib/cn.ts` — duplicate class-merging wrappers `MUST NOT` be created.

## 2. Naming Convention

| Artifact | Convention | Example |
|---|---|---|
| Semantic color tokens | `--color-<role>[-<tone>][-foreground]` | `--color-surface-subtle`, `--color-danger-foreground` |
| Font tokens | `--font-<family>` | `--font-sans`, `--font-mono` |
| Primitive variant map | `UPPER_SNAKE_CASE` static record | `TONE_CLASS_MAP`, `BADGE_SIZE_MAP` |
| `cva` variant config | `<component>Variants` | `buttonVariants`, `alertVariants` |
| Class-merging utility | `cn` | `src/lib/cn.ts` |
| Custom utility / layer | Lowercase `kebab-case` inside `@layer` | `@utility scrollbar-thin` |

- Token names `MUST` express **semantic role** (`surface`, `foreground-muted`, `border`, `danger`), never raw palette hue (`slate-900`, `blue-500`) inside product components.
- Interactive modifiers `SHOULD` follow a consistent order: layout/box, spacing, typography, color/surface, border/shadow, state (`hover:`, `focus-visible:`, `active:`, `disabled:`, `aria-invalid:`, `data-[state=open]:`, `motion-reduce:`), enforced by formatter sorting.

## 3. Architecture

- **Semantic tokens & dark mode:** Light and dark values `MUST` be defined solely under `:root` and `.dark` CSS custom properties mapped via `@theme inline` per [ui-ux/design-tokens.md](../../.ai/ui-ux/design-tokens.md) and [ui-ux/dark-mode.md](../../.ai/ui-ux/dark-mode.md). Components `MUST NOT` scatter raw `dark:bg-slate-*` overrides when semantic tokens apply.
- **Zero dynamic class interpolation:** Tailwind scans source statically. Class names `MUST NOT` be assembled with runtime template interpolation; use explicit static lookup maps or `cva` variants so production purges never drop classes.
- **Variant discipline (`cva`):** Any UI primitive with 2+ visual axes or 3+ variants `MUST` use `class-variance-authority` (`cva`) rather than nested ternary strings.
- **Predictable class merging:** Consumer-overridable components `MUST` combine internal variants with incoming `className` through `cn()` (`clsx` + `tailwind-merge`).
- **Logical properties for RTL:** Shared layout and UI primitives `MUST` prefer logical utilities (`ms-`, `me-`, `ps-`, `pe-`, `text-start`, `text-end`, `start-`, `end-`) over physical left/right equivalents.
- **Avoid `@apply` and `!important`:** `@apply` `MUST` be reserved strictly for minimal base resets or third-party overrides — never for recreating large semantic `.btn-primary` stylesheets. Utility `!` overrides `MUST NOT` be used to fight specificity; resolve conflicts via `@layer` ordering or `tailwind-merge`.
- **Scale & inline-style discipline:** Arbitrary bracket values (`w-[347px]`, `text-[13px]`) `SHOULD` be avoided in favor of design-system scale tokens from [ui-ux/spacing-grid.md](../../.ai/ui-ux/spacing-grid.md) and [ui-ux/typography.md](../../.ai/ui-ux/typography.md). Inline `style` props `MUST` be reserved exclusively for runtime geometry (virtualizer transforms, chart coordinates, progress percentages).
- **Responsive mobile-first:** Breakpoints `MUST` build mobile-first per [ui-ux/responsive-design.md](../../.ai/ui-ux/responsive-design.md) and [frontend/responsive.md](../../.ai/frontend/responsive.md). Flex/grid children applying `truncate` or `break-words` `MUST` include `min-w-0`.
- **Deterministic sorting:** Prettier (`prettier-plugin-tailwindcss`) or equivalent Biome/ESLint class sorting `MUST` run automatically so class diffs remain minimal and reviewable.

## 4. Security Rules

- **No untrusted class or style injection:** User-, database-, or query-supplied strings `MUST NOT` be passed directly into `className`, CSS custom property values, or inline `style` objects (prevents CSS injection / UI spoofing / clickjacking overlays).
- **Strict allowlist mapping:** When visual themes, badge colors, or statuses originate from backend enums, map them through a closed static record with a safe fallback — never pass raw tokens into DOM attributes.
- **Anti-clickjacking & overlay integrity:** Global modals, security confirmations, and destructive dialogs `MUST` maintain unambiguous `z-index` tokens, non-transparent backdrop separation, and non-spoofable visual hierarchy.
- **Focus & contrast safety:** Removing focus indicators (`outline-none`) without an explicit high-contrast `focus-visible:ring-2 focus-visible:ring-ring` replacement `MUST NOT` occur (prevents invisible keyboard focus and WCAG 2.2 AA failure).
- **CSP compatibility:** Avoid runtime CSS-in-JS injection that forces broad `'unsafe-inline'` `style-src` exemptions; Tailwind's compiled static stylesheet `MUST` remain CSP-friendly per [security/headers.md](../../.ai/security/headers.md).

## 5. Performance Rules

- **Static compile-time CSS:** Keep compiled CSS minimal by relying on Tailwind's static content scanning and avoiding safelist bloat. Only safelist classes when proven unavoidable and bounded.
- **GPU-composited animations only:** Transition and animate `transform` and `opacity` only — never `width`, `height`, `top`, `left`, or `filter` on scroll/interaction loops per [ui-ux/motion-microinteractions.md](../../.ai/ui-ux/motion-microinteractions.md) and [frontend/animations.md](../../.ai/frontend/animations.md).
- **Zero transition-all spam:** Prefer explicit transition properties (`transition-colors`, `transition-transform`, `transition-opacity`) over `transition-all` to prevent unintended layout/paint thrash.
- **Reduced motion:** All non-essential transitions and keyframe animations `MUST` apply `motion-reduce:transition-none` / `motion-reduce:animate-none`.
- **Single stylesheet entry:** Avoid importing duplicate Tailwind entries across feature bundles or CSS modules that inflate CSS payload and duplicate reset rules.
- **Content-visibility & paint hygiene:** Long off-screen sections `SHOULD` evaluate `content-visibility` carefully (respecting accessibility and scroll-position accuracy).

## 6. Testing Rules

| Layer | Tooling | Mandatory Verification |
|---|---|---|
| Visual token & theme parity | Playwright / Storybook | Light and dark themes render with expected semantic contrast and zero unstyled flash |
| Contrast & WCAG 2.2 AA | `@axe-core/playwright` | Text >= 4.5:1 (3:1 large text/UI icons), visible `focus-visible` ring on every interactive control |
| Responsive overflow | Playwright multi-viewport | Zero horizontal overflow or clipped labels at 320px, 768px, 1280px, 1440px |
| RTL readiness (where applicable) | Playwright `dir="rtl"` | Logical spacing, icon alignment, and text start/end flip cleanly |
| Production purge integrity | CI production build | Verify dynamically mapped status/tone classes exist in built CSS output |

- Automated checks `SHOULD` assert zero accidental raw hex/RGB colors inside component code when design tokens cover the role.

## 7. Code Review Checklist

- [ ] No dynamic class string interpolation anywhere in JSX/TS.
- [ ] Semantic design tokens used instead of raw palette hues or scattered `dark:*` overrides.
- [ ] Consumer-extensible primitives compose classes via `cn()` and multi-axis variants use `cva`.
- [ ] Logical properties (`ms-`, `me-`, `ps-`, `pe-`, `text-start`, `text-end`) used in shared primitives.
- [ ] Every `outline-none` paired with an accessible `focus-visible:ring-*` indicator.
- [ ] Zero `@apply` bloat, zero arbitrary magic numbers where scale tokens exist, zero `!important` hacks.
- [ ] `min-w-0` paired with `truncate`/`break-words` inside flex/grid items.
- [ ] Explicit `transition-*` properties (no `transition-all`) and `motion-reduce:` respected.
- [ ] Untrusted backend values mapped through strict static lookup records before styling.
- [ ] Class order formatted cleanly by automated Tailwind class sorter.

## 8. Common Mistakes

| Mistake | Impact | Required Fix |
|---|---|---|
| Dynamic template class interpolation | Classes purged in prod; broken UI | Use static lookup map or `cva` variant |
| Concatenating conflicting classes via string templates | Cascade order bugs (`px-4` beats `px-2`) | Compose through `cn()` (`tailwind-merge`) |
| Shipping `focus:outline-none` alone | Fails WCAG 2.2 AA; breaks keyboard UX | Add `focus-visible:ring-2 focus-visible:ring-ring` |
| Recreating CSS classes via `@apply` | Bloats stylesheet, hides coupling | Compose variants in React + `cva` |
| Scattering raw palette colors (`bg-gray-100 dark:bg-gray-900`) | Breaks theming & contrast consistency | Use semantic tokens (`bg-surface`, `text-foreground`) |
| Using physical `ml-`/`pr-`/`text-left` in primitives | Breaks RTL layouts | Use `ms-`/`pe-`/`text-start` |
| Missing `min-w-0` on flex children with `truncate` | Blows out container width horizontally | Add `min-w-0` to flex/grid child |
| Using `transition-all` on complex tables/cards | Paint/layout jank during interaction | Specify `transition-colors` or `transition-transform` |

## 9. AI Instructions

1. **Detect Tailwind version first:** Read `package.json` and `src/styles/globals.css` (or `tailwind.config.*`) before writing styles — never emit v3 directives in v4 projects or vice versa.
2. **Use existing tokens only:** Inspect `@theme` / CSS variables before introducing classes; never invent non-existent semantic token names.
3. **Always enforce static class safety:** Never interpolate variables into Tailwind utility strings. Always write explicit closed maps or `cva` definitions.
4. **Preserve accessibility by default:** Include `focus-visible` states, `aria-invalid:` styling hooks, `disabled:` affordances, WCAG contrast pairs, and `motion-reduce:` on every interactive component.
5. **Respect `cn()` and sorting:** Import the canonical `cn()` helper and keep class strings cleanly grouped.
6. **Verify built CSS:** Check production build output when introducing new theme tokens, custom `@utility` definitions, or variant maps.

## 10. Production Checklist

- [ ] Single Tailwind CSS entry compiled cleanly with zero unknown-utility or deprecation warnings.
- [ ] All `:root` and `.dark` semantic tokens verified against WCAG 2.2 AA contrast thresholds per [ui-ux/color-contrast.md](../../.ai/ui-ux/color-contrast.md).
- [ ] Zero unstyled flash (FOUC) or theme flicker on initial SSR hydration.
- [ ] All dynamic state/tone/variant classes verified present in the minified production stylesheet.
- [ ] Class-sorting formatter runs cleanly in CI/pre-commit.
- [ ] Responsive layouts verified across mobile, tablet, desktop, and narrow 320px viewports.
- [ ] Reduced-motion overrides verified on every animated primitive and drawer/modal.
- [ ] CSS payload size stays within application performance budget per [frontend/performance.md](../../.ai/frontend/performance.md).
- [ ] Production CSP works cleanly with compiled Tailwind stylesheet (zero runtime style injection errors).
