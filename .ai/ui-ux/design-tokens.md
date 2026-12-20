# Design Tokens Architecture (3-Tier Semantic System)

> **Scope:** Cross-platform token taxonomy following W3C Design Tokens Community Group (DTCG) format, CSS custom properties, and Tailwind CSS v4 `@theme` bindings.  
> **Companion:** [color-contrast.md](./color-contrast.md) · [typography.md](./typography.md) · [spacing-grid.md](./spacing-grid.md) · [dark-mode.md](./dark-mode.md)

---

## 1. Three-Tier Architecture (`MUST`)

Never bind application components directly to raw palette values. Strict indirection separates brand re-theming, dark mode inversion, and density modes from component code.

```text
Tier 1: Primitive (Global)       Tier 2: Semantic (Alias)           Tier 3: Component (Scoped)
──────────────────────────       ────────────────────────           ──────────────────────────
--primitive-neutral-0            --color-bg-canvas                  --btn-primary-bg
--primitive-neutral-950    ───►  --color-text-primary         ───►  --table-header-bg
--primitive-blue-600             --color-accent-solid               --input-border-focus
--primitive-space-4              --space-control-px                 --dialog-padding
```

| Tier | Responsibility | Allowed Consumers | Changes on Theme Switch? |
|---|---|---|---|
| **Tier 1: Primitive** | Raw immutable scale values (OKLCH colors, px/rem steps, durations, radii). No UI meaning. | Tier 2 Semantic tokens only | **No** |
| **Tier 2: Semantic** | Role & intent aliases (`bg-surface`, `text-muted`, `border-subtle`, `status-danger-bg`). | App layouts, utility classes, Tier 3 tokens | **Yes** (`light` / `dark` / `high-contrast` / `brand`) |
| **Tier 3: Component** | Optional component-specific contract overrides when semantics differ across states. | Only that component's stylesheet/variants | Inherits from Tier 2 |

### Forbidden Usage (`MUST NOT`)
- Using `--primitive-*` or Tailwind raw scale utilities (`bg-slate-100`, `text-gray-500`) inside feature components when multi-theme or white-label support exists.
- Naming semantic tokens by hue (`--color-blue-button`) instead of intent (`--color-action-primary`).
- Encoding pixel units in color-like names or mixing spacing values into layout heights arbitrarily.

---

## 2. Canonical Naming Convention

Pattern: `--{category}-{role}-{variant?}-{state?}`

- **Categories:** `color`, `space`, `font`, `text`, `leading`, `tracking`, `radius`, `shadow`, `border`, `z`, `duration`, `ease`.
- **Color Roles:**
  - `bg`: `canvas`, `surface`, `surface-subtle`, `surface-raised`, `surface-overlay`, `surface-inverse`, `backdrop`
  - `text`: `primary`, `secondary`, `muted`, `inverse`, `disabled`, `link`, `on-accent`
  - `border`: `subtle`, `default`, `strong`, `focus`, `divider`
  - `accent`: `solid`, `hover`, `active`, `subtle`, `muted`, `text`
  - `status`: `{success|warning|danger|info}-{solid|bg|border|text|icon}`
- **Interactive States:** default (omitted), `hover`, `active`, `focus`, `selected`, `disabled`.

---

## 3. Production CSS Token Layer

```css
/* tokens/primitives.css — Tier 1 (never reference directly in UI components) */
:root {
  /* Neutrals (cool-neutral OKLCH ramp with uniform perceptual steps) */
  --primitive-neutral-0:   oklch(100% 0 0);
  --primitive-neutral-25:  oklch(99% 0.002 250);
  --primitive-neutral-50:  oklch(97.5% 0.003 250);
  --primitive-neutral-100: oklch(94.5% 0.005 250);
  --primitive-neutral-200: oklch(89.5% 0.008 250);
  --primitive-neutral-300: oklch(82% 0.011 250);
  --primitive-neutral-400: oklch(68% 0.014 250);
  --primitive-neutral-500: oklch(55% 0.016 250);
  --primitive-neutral-600: oklch(44% 0.015 250);
  --primitive-neutral-700: oklch(34% 0.013 250);
  --primitive-neutral-800: oklch(25% 0.011 250);
  --primitive-neutral-900: oklch(18% 0.010 250);
  --primitive-neutral-950: oklch(13% 0.009 250);

  /* Brand accent (replace hue/chroma per product; re-verify contrast) */
  --primitive-brand-50:  oklch(96.5% 0.020 258);
  --primitive-brand-100: oklch(92.5% 0.045 258);
  --primitive-brand-500: oklch(56% 0.190 258);
  --primitive-brand-600: oklch(48% 0.185 258);
  --primitive-brand-700: oklch(41% 0.165 258);

  /* Status primitives */
  --primitive-green-50:  oklch(96.5% 0.028 152);
  --primitive-green-600: oklch(47% 0.145 152);
  --primitive-green-700: oklch(39% 0.125 152);

  --primitive-amber-50:  oklch(97% 0.035 80);
  --primitive-amber-600: oklch(55% 0.145 72);
  --primitive-amber-800: oklch(40% 0.110 68);

  --primitive-red-50:  oklch(96.5% 0.026 25);
  --primitive-red-600: oklch(52% 0.195 25);
  --primitive-red-700: oklch(44% 0.175 25);

  --primitive-sky-50:  oklch(96.5% 0.022 235);
  --primitive-sky-600: oklch(49% 0.140 235);
  --primitive-sky-700: oklch(41% 0.120 235);

  /* Radii & Motion primitives */
  --primitive-radius-xs: 0.25rem;  /* 4px  */
  --primitive-radius-sm: 0.375rem; /* 6px  */
  --primitive-radius-md: 0.5rem;   /* 8px  */
  --primitive-radius-lg: 0.75rem;  /* 12px */
  --primitive-radius-xl: 1rem;     /* 16px */
  --primitive-radius-full: 9999px;

  --primitive-duration-instant: 80ms;
  --primitive-duration-fast: 150ms;
  --primitive-duration-normal: 220ms;
  --primitive-duration-slow: 320ms;

  --primitive-ease-out: cubic-bezier(0.22, 1, 0.36, 1);
  --primitive-ease-in: cubic-bezier(0.64, 0, 0.78, 0);
  --primitive-ease-in-out: cubic-bezier(0.4, 0, 0.2, 1);
}

/* tokens/semantic.css — Tier 2 (Light default) */
:root,
[data-theme="light"] {
  color-scheme: light;

  --color-bg-canvas:          var(--primitive-neutral-25);
  --color-bg-surface:         var(--primitive-neutral-0);
  --color-bg-surface-subtle:  var(--primitive-neutral-50);
  --color-bg-surface-raised:  var(--primitive-neutral-0);
  --color-bg-surface-overlay: var(--primitive-neutral-0);
  --color-bg-surface-hover:   var(--primitive-neutral-50);
  --color-bg-surface-selected: var(--primitive-brand-50);
  --color-bg-backdrop:        oklch(13% 0.009 250 / 0.45);

  --color-text-primary:       var(--primitive-neutral-950);
  --color-text-secondary:     var(--primitive-neutral-600);
  --color-text-muted:         var(--primitive-neutral-500);
  --color-text-disabled:      var(--primitive-neutral-400);
  --color-text-on-accent:     var(--primitive-neutral-0);

  --color-border-subtle:      var(--primitive-neutral-100);
  --color-border-default:     var(--primitive-neutral-200);
  --color-border-strong:      var(--primitive-neutral-300);
  --color-border-focus:       var(--primitive-brand-600);

  --color-accent-solid:       var(--primitive-brand-600);
  --color-accent-hover:       var(--primitive-brand-700);
  --color-accent-subtle:      var(--primitive-brand-50);
  --color-accent-text:        var(--primitive-brand-700);

  --color-status-success-bg:     var(--primitive-green-50);
  --color-status-success-text:   var(--primitive-green-700);
  --color-status-success-border: oklch(84% 0.075 152);
  --color-status-success-solid:  var(--primitive-green-600);

  --color-status-warning-bg:     var(--primitive-amber-50);
  --color-status-warning-text:   var(--primitive-amber-800);
  --color-status-warning-border: oklch(85% 0.095 80);
  --color-status-warning-solid:  var(--primitive-amber-600);

  --color-status-danger-bg:      var(--primitive-red-50);
  --color-status-danger-text:    var(--primitive-red-700);
  --color-status-danger-border:  oklch(84% 0.085 25);
  --color-status-danger-solid:   var(--primitive-red-600);

  --color-status-info-bg:        var(--primitive-sky-50);
  --color-status-info-text:      var(--primitive-sky-700);
  --color-status-info-border:    oklch(85% 0.065 235);
  --color-status-info-solid:     var(--primitive-sky-600);

  /* Elevation shadows (subtle directional + ambient pair) */
  --shadow-xs: 0 1px 2px oklch(13% 0.01 250 / 0.05);
  --shadow-sm: 0 1px 3px oklch(13% 0.01 250 / 0.08), 0 1px 2px oklch(13% 0.01 250 / 0.04);
  --shadow-md: 0 4px 12px oklch(13% 0.01 250 / 0.08), 0 1px 3px oklch(13% 0.01 250 / 0.05);
  --shadow-lg: 0 12px 32px oklch(13% 0.01 250 / 0.12), 0 2px 6px oklch(13% 0.01 250 / 0.06);
  --shadow-focus-ring: 0 0 0 2px var(--color-bg-surface), 0 0 0 4px var(--color-border-focus);
}
```

### Tailwind CSS v4 Bridge (`@theme inline`)

```css
@theme inline {
  --color-canvas: var(--color-bg-canvas);
  --color-surface: var(--color-bg-surface);
  --color-surface-subtle: var(--color-bg-surface-subtle);
  --color-surface-raised: var(--color-bg-surface-raised);
  --color-surface-overlay: var(--color-bg-surface-overlay);

  --color-fg: var(--color-text-primary);
  --color-fg-secondary: var(--color-text-secondary);
  --color-fg-muted: var(--color-text-muted);

  --color-border: var(--color-border-default);
  --color-border-subtle: var(--color-border-subtle);
  --color-border-strong: var(--color-border-strong);

  --color-accent: var(--color-accent-solid);
  --color-accent-hover: var(--color-accent-hover);
  --color-accent-subtle: var(--color-accent-subtle);
  --color-accent-fg: var(--color-text-on-accent);

  --color-success: var(--color-status-success-solid);
  --color-warning: var(--color-status-warning-solid);
  --color-danger: var(--color-status-danger-solid);
  --color-info: var(--color-status-info-solid);
}
```

---

## 4. W3C DTCG JSON Source Format (Figma / Multi-Platform Sync)

Store canonical source tokens in `tokens/*.tokens.json` and compile to CSS, TypeScript constants, iOS Swift, and Android XML via Style Dictionary v4:

```json
{
  "color": {
    "bg": {
      "surface": {
        "$type": "color",
        "$value": "{primitive.neutral.0}",
        "$description": "Primary card, panel, and table row surface."
      }
    },
    "accent": {
      "solid": {
        "$type": "color",
        "$value": "{primitive.brand.600}",
        "$description": "Primary action background. Paired with color.text.on-accent."
      }
    }
  }
}
```

---

## 5. Multi-Brand / Tenant White-Labeling

For SaaS products offering tenant branding:
1. Override only **brand accent primitives** inside a scoped `[data-tenant-theme]` stylesheet or server-injected `:root` style block validated against an allowlisted OKLCH/hex schema.
2. Compute and enforce `on-accent` foreground (`white` vs `neutral-950`) at save time using WCAG contrast (`>= 4.5:1`) so tenant colors cannot break button legibility.
3. Never allow tenants to override semantic status tokens (`success`, `warning`, `danger`) — financial and operational alerts must remain unambiguous.

---

## 6. Governance & Versioning

- **Breaking changes** (renaming/removing semantic tokens) follow expand-contract: add new alias, deprecate old alias with `@deprecated` doc + codemod for one release, then delete.
- **CI gate:** Run automated Style Dictionary build check and regex/lint rule flagging raw `#hex`, `rgb(`, `hsl(`, or `oklch(` literals inside `src/components/**`.
