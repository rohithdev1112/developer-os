# React Native: Responsive Layout, Safe Areas, Foldable & Accessibility Scaling

> **Purpose:** Engineering standards for multi-screen responsiveness across phones, tablets, foldables, landscape, Android 15 edge-to-edge, Dynamic Island/notches, Dynamic Type / Font Scaling, and RTL locales.  
> **Companions:** [theme.md](./theme.md), [theming.md](./theming.md), [forms.md](./forms.md).

---

## 1. Layout Rules (Zero Magic Screen Math)

- **Prefer Flexbox, `gap`, `aspectRatio`, and percentage constraints** over hardcoded pixel widths (`width: 375`).
- **Never cache `Dimensions.get('window')` at module top level.** Module-level reads break instantly on rotation, iPad Split View, Android multi-window, and foldable unfold/fold transitions. Always use `useWindowDimensions()`.
- **Avoid naive linear `scale(size)` utilities** that inflate body fonts to billboard proportions on iPads and cramp tablets with oversized cards. Use semantic **layout breakpoints** and **max content widths**.

---

## 2. Breakpoint & Content Constraint Helper

```ts
// src/shared/theme/breakpoints.ts
import { useWindowDimensions } from 'react-native';

export const BREAKPOINTS = {
  compact: 0,      // Phones (< 600dp)
  medium: 600,     // Foldables unfolded, small tablets (600–839dp)
  expanded: 840,   // Large tablets, desktop web (>= 840dp)
} as const;

export type WindowSizeClass = 'compact' | 'medium' | 'expanded';

export function useWindowSizeClass(): {
  width: number;
  height: number;
  sizeClass: WindowSizeClass;
  isLandscape: boolean;
  isTabletLayout: boolean;
} {
  const { width, height } = useWindowDimensions();
  const sizeClass: WindowSizeClass =
    width >= BREAKPOINTS.expanded ? 'expanded' : width >= BREAKPOINTS.medium ? 'medium' : 'compact';

  return {
    width,
    height,
    sizeClass,
    isLandscape: width > height,
    isTabletLayout: sizeClass !== 'compact',
  };
}
```

### Adaptive Patterns by Window Size Class
- **Compact (`< 600dp`):** Single-column layout, bottom tabs, full-width primary CTAs.
- **Medium (`600–839dp`):** 2-column grid for cards, `maxWidth: 640` centered form containers.
- **Expanded (`>= 840dp`):** Master-detail split view (list + detail side-by-side) or navigation rail instead of stretched bottom tabs; cap readable prose at `65ch` (`~680dp`).

---

## 3. Safe Areas & Android 15 Edge-to-Edge

- Always wrap root app with `SafeAreaProvider` from `react-native-safe-area-context` (never deprecated core `SafeAreaView`, which only handles iOS).
- On **Android 15+ (SDK 35)**, edge-to-edge is **enforced by default**: content renders behind status bar and gesture navigation bar.
  - Apply `useSafeAreaInsets()` padding explicitly on headers, sticky footers, bottom sheets, and FABs (`paddingBottom: Math.max(insets.bottom, spacing.md)`).
  - Never hardcode `statusBarHeight = 24` or `bottomInset = 34`.
- For scrollable lists (`FlatList` / `FlashList`), apply `insets.bottom` to `contentContainerStyle.paddingBottom` — **not** as an opaque bottom margin — so content scrolls naturally behind translucent system bars.

---

## 4. Font Scaling & Accessibility (WCAG 2.2 AA)

- **Respect user Dynamic Type / font scaling by default.** Do **not** blanket-disable `allowFontScaling={false}` globally — that violates accessibility standards and fails enterprise WCAG audits.
- **Cap only rigid chrome** (tab bar labels, compact badge pills, numeric icon counters) via `maxFontSizeMultiplier={1.3}` while allowing body copy, forms, and lists to scale up to `2.0x`.
- **Never fix button/row heights** (`height: 44`) around text labels; use `minHeight: 44` (iOS HIG) / `minHeight: 48` (Android Material) + vertical padding so scaled text expands gracefully instead of clipping.
- **Touch targets:** Minimum `44 × 44 pt` (iOS) / `48 × 48 dp` (Android). Use `hitSlop={{ top: 8, bottom: 8, left: 8, right: 8 }}` on compact icon buttons.

---

## 5. RTL & Internationalization Layout Discipline

- Use logical flexbox properties exclusively: `paddingStart` / `paddingEnd`, `marginStart` / `marginEnd`, `start` / `end` instead of `left` / `right` / `paddingLeft` / `marginRight`.
- Mirror directional icons (chevrons, back arrows, send icons) under `I18nManager.isRTL`, while keeping non-directional symbols (clocks, play media icons, brand logos) unmirrored.
- Budget **+30–40% horizontal expansion** for German/French/Russian translations and variable vertical line-heights for Arabic/Devanagari/CJK scripts.

---

## 6. Device Verification Matrix

Test key flows on at least:
1. Small phone (`360 × 640dp` / iPhone SE 375pt) — truncation & keyboard overlap.
2. Flagship notched/Dynamic Island phone (edge-to-edge top & bottom insets).
3. Tablet / unfolded foldable (`>= 768dp`) + orientation change live.
4. `fontScale = 1.5–2.0` on forms, checkout summary, and list rows.
5. RTL pseudo-locale (if shipping localized markets).
