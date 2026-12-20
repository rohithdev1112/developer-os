# React Native: Design Tokens, Color, Typography & Elevation Scales

> **Purpose:** Static design-token architecture (primitive → semantic → component tiers), color contrast guarantees (WCAG 2.2 AA), typography ramp, spacing/radius grid, shadows/elevation, and motion timing constants.  
> **Companions:** [theming.md](./theming.md) (dynamic runtime light/dark/multi-brand switching & appearance hydration), [responsive.md](./responsive.md), [project-structure.md](./project-structure.md).

---

## 1. Scope & Cross-Reference

This file defines **what the design tokens are** (schema, scales, values, contrast rules). For **how themes switch at runtime** (light/dark/system, high contrast, multi-tenant branding, zero-flash startup, styling engine choice), see [theming.md](./theming.md).

---

## 2. Three-Tier Token Architecture

Never reference raw hex codes (`#2563EB`) or magic numbers (`padding: 13`) inside feature components. Map tokens through three strict tiers:

1. **Primitive Tokens (`palette.*`, `spaceScale.*`):** Raw visual values (`blue.600 = '#2563EB'`). **Never imported directly by UI screens.**
2. **Semantic Tokens (`colors.*`, `typography.*`, `spacing.*`):** Intent-named tokens mapped per theme (`colors.actionPrimary`, `colors.surfaceElevated`, `colors.textMuted`, `colors.borderSubtle`, `colors.danger`).
3. **Component Tokens (optional):** Used only for complex design-system primitives (`button.height.md`, `input.borderWidth.focus`).

---

## 3. Core Semantic Color Contract & Contrast Gates

Every foreground/background semantic pairing **must** pass WCAG 2.2 AA before merging:
- Normal text (`< 18pt` / `< 14pt bold`): contrast **>= 4.5:1**
- Large text (`>= 18pt` / `>= 14pt bold`) & UI icons/borders: contrast **>= 3.0:1**

```ts
// src/shared/theme/tokens.ts
export interface SemanticColors {
  bgCanvas: string;        // Root app screen background
  bgSurface: string;       // Cards, sheets, list rows
  bgSurfaceSunken: string; // Inputs, secondary wells, skeletons
  bgSurfaceElevated: string; // Modals, popovers, dropdowns
  textPrimary: string;     // Main body & headings (>= 4.5:1 on bgCanvas/bgSurface)
  textSecondary: string;   // Captions, metadata (>= 4.5:1 on bgSurface)
  textInverse: string;     // Text on actionPrimary / dark toast
  borderSubtle: string;    // Dividers, card hairlines
  borderStrong: string;    // Focused/active input borders (>= 3:1)
  actionPrimary: string;
  actionPrimaryPressed: string;
  actionSecondary: string;
  statusSuccess: string;
  statusSuccessBg: string;
  statusWarning: string;
  statusWarningBg: string;
  statusDanger: string;
  statusDangerBg: string;
  focusRing: string;
}

export const spacing = {
  xxs: 2,
  xs: 4,
  sm: 8,
  md: 12,
  lg: 16,
  xl: 24,
  xxl: 32,
  xxxl: 48,
} as const;

export const radius = {
  none: 0,
  sm: 6,
  md: 10,
  lg: 14,
  xl: 20,
  pill: 9999,
} as const;

export const zIndex = {
  base: 0,
  stickyHeader: 10,
  fab: 20,
  sheetBackdrop: 40,
  sheet: 50,
  toast: 80,
  privacyOverlay: 100,
} as const;
```

> **Dark Mode Elevation Rule:** Do **not** rely on dark drop shadows in dark themes (they disappear against near-black surfaces). Express elevation via progressively lighter surface luminance steps (`bgCanvas` → `bgSurface` → `bgSurfaceElevated`) plus hairline `borderSubtle`.

---

## 4. Typography Ramp

- Restrict to **1 primary font family** (plus optional monospace for tabular IDs/code/ledgers). Pre-bundle custom `.ttf`/`.otf` weights via `expo-font` or native font linking; load **only** weights actually used (typically 400, 500, 600, 700) to control app binary size.
- Use `fontVariant: ['tabular-nums']` on **all** prices, invoice totals, counters, timers, and table columns so digits never jitter during updates.
- Pair every `fontSize` with explicit `lineHeight` (~1.2× for display, ~1.4–1.5× for body) to avoid Android font clipping on ascenders/descenders.

```ts
export const typography = {
  display: { fontSize: 28, lineHeight: 34, fontWeight: '700' as const, letterSpacing: -0.4 },
  titleLg: { fontSize: 22, lineHeight: 28, fontWeight: '700' as const, letterSpacing: -0.2 },
  titleMd: { fontSize: 18, lineHeight: 24, fontWeight: '600' as const },
  bodyLg: { fontSize: 16, lineHeight: 24, fontWeight: '400' as const },
  bodyMd: { fontSize: 14, lineHeight: 20, fontWeight: '400' as const },
  labelMd: { fontSize: 14, lineHeight: 18, fontWeight: '600' as const },
  caption: { fontSize: 12, lineHeight: 16, fontWeight: '500' as const },
  numeric: { fontSize: 16, lineHeight: 22, fontWeight: '600' as const, fontVariant: ['tabular-nums' as const] },
} as const;
```

---

## 5. Cross-Platform Elevation & Shadows

Use unified elevation tokens mapping iOS `shadow*` + Android `elevation` (and subtle dark-mode border). On RN 0.76+ New Architecture, CSS `boxShadow` string syntax is supported on Fabric; verify compatibility across target OS versions before migrating off `shadow*`/`elevation`.

---

## 6. Motion & Micro-Interaction Tokens

```ts
export const motion = {
  duration: {
    instant: 100,   // Press feedback, ripple
    fast: 180,      // Toggles, chips, tab indicator
    normal: 260,    // Modals, accordions, toasts
    slow: 380,      // Full sheet / onboarding step
  },
  spring: {
    snappy: { damping: 20, stiffness: 320, mass: 0.8 },
    gentle: { damping: 24, stiffness: 180, mass: 1 },
  },
} as const;
```

- Animate GPU-composited properties only: `transform` and `opacity` (never `width`/`height`/`top`/`left` in JS-driven loops).
- Never couple motion timing to arbitrary `setTimeout` delays; always drive interruptible transitions via Reanimated shared values.
