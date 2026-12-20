# React Native: Dynamic Runtime Theming & Appearance Architecture

> **Purpose:** Runtime light/dark/system/high-contrast theme switching, zero-flash startup hydration, OS accessibility preferences (`reduceMotion`, `boldText`, contrast), multi-tenant white-label branding, and styling-engine selection.  
> **Companions:** [theme.md](./theme.md) (static design tokens, color/typography/spacing scales), [responsive.md](./responsive.md), [state-management.md](./state-management.md).

---

## 1. Scope & Cross-Reference

For the token schema, scales, contrast ratios, and typography ramp itself, see [theme.md](./theme.md). This document governs **runtime resolution, persistence, switching performance, and platform synchronization**.

---

## 2. Styling Engine Decision Guide

| Engine | Best Fit | Performance Profile | Notes |
|---|---|---|---|
| **React Native StyleSheet + lightweight `ThemeProvider`** | Small–medium apps, strict minimal deps | Zero compiler overhead; memoize styles per theme change | Keep theme context lean; split dispatch from value |
| **`react-native-unistyles` v3 (C++/JSI)** | High-frequency 60/120fps apps, multi-brand, breakpoints | Updates styles natively via ShadowTree without JS tree re-render | Best runtime theme-switch performance on Fabric |
| **NativeWind v4 (Tailwind)** | Monorepos sharing design language with Next.js web | Compile-time CSS vars + runtime dark toggle | Verify RN New Architecture & Reanimated version matrix |

---

## 3. Runtime Theme Resolution & Zero-Flash Hydration

Priority order when resolving the active theme:
1. **Explicit user override** stored synchronously in MMKV (`'light' | 'dark' | 'system'`).
2. **OS system appearance** (`useColorScheme()` / `Appearance.getColorScheme()`).
3. **Fallback:** `'light'` (when OS returns `null` / `unspecified`).

**Critical Zero-Flash Rules:**
- Configure native root window background colors (`userInterfaceStyle: 'automatic'` in `app.config.ts`, `values-night/colors.xml` on Android, adaptive launch storyboard on iOS) so no white flash blinds dark-mode users during native cold start before JS executes.
- Sync `MMKV` synchronously on app init (`deviceStorage.getString('ui.theme_mode')`) — never await `AsyncStorage` asynchronously and flip light → dark mid-frame.
- Update **System UI chrome** (`StatusBar` / `expo-status-bar`, Android navigation bar icon style, `SystemUI.setBackgroundColorAsync`) alongside theme changes.

```tsx
// src/shared/theme/ThemeProvider.tsx
import React, { createContext, useContext, useEffect, useMemo, useState } from 'react';
import { AccessibilityInfo, useColorScheme } from 'react-native';
import { StatusBar } from 'expo-status-bar';
import * as SystemUI from 'expo-system-ui';
import { deviceStorage } from '../db/storage';
import { darkColors, lightColors } from './palettes';
import type { SemanticColors } from './tokens';

export type ThemeMode = 'system' | 'light' | 'dark';
export type ResolvedScheme = 'light' | 'dark';

interface ThemeContextValue {
  mode: ThemeMode;
  scheme: ResolvedScheme;
  colors: SemanticColors;
  reduceMotion: boolean;
  setMode: (mode: ThemeMode) => void;
}

const STORAGE_KEY = 'ui.theme_mode.v1';
const ThemeContext = createContext<ThemeContextValue | null>(null);

function readInitialMode(): ThemeMode {
  const stored = deviceStorage.getString(STORAGE_KEY);
  return stored === 'light' || stored === 'dark' || stored === 'system' ? stored : 'system';
}

export function ThemeProvider({ children }: { children: React.ReactNode }) {
  const systemScheme = useColorScheme();
  const [mode, setModeState] = useState<ThemeMode>(readInitialMode);
  const [reduceMotion, setReduceMotion] = useState(false);

  const scheme: ResolvedScheme =
    mode === 'system' ? (systemScheme === 'dark' ? 'dark' : 'light') : mode;

  const colors = scheme === 'dark' ? darkColors : lightColors;

  useEffect(() => {
    void AccessibilityInfo.isReduceMotionEnabled().then(setReduceMotion);
    const sub = AccessibilityInfo.addEventListener('reduceMotionChanged', setReduceMotion);
    return () => sub.remove();
  }, []);

  useEffect(() => {
    void SystemUI.setBackgroundColorAsync(colors.bgCanvas);
  }, [colors.bgCanvas]);

  const setMode = (next: ThemeMode) => {
    setModeState(next);
    deviceStorage.set(STORAGE_KEY, next);
  };

  const value = useMemo<ThemeContextValue>(
    () => ({ mode, scheme, colors, reduceMotion, setMode }),
    [mode, scheme, colors, reduceMotion],
  );

  return (
    <ThemeContext.Provider value={value}>
      <StatusBar style={scheme === 'dark' ? 'light' : 'dark'} />
      {children}
    </ThemeContext.Provider>
  );
}

export function useTheme(): ThemeContextValue {
  const ctx = useContext(ThemeContext);
  if (!ctx) throw new Error('useTheme must be used inside ThemeProvider');
  return ctx;
}
```

---

## 4. Reduced Motion & Accessibility Respect

- Always read `reduceMotion` from `AccessibilityInfo` (or Reanimated `useReducedMotion()`).
- When enabled: replace spring slides, parallax headers, shimmer waves, and bouncing cards with instant state swaps or brief `120ms` opacity fades.
- Support **high-contrast mode** (`prefers-contrast` / iOS `AccessibilityInfo.isInvertColorsEnabled` / increased border contrast tokens) where required by enterprise/gov compliance.

---

## 5. Multi-Tenant / White-Label Runtime Branding

For SaaS apps where tenants customize primary brand color and logo:
1. Validate server-returned brand hex values strictly via regex (`/^#[0-9A-Fa-f]{6}$/`).
2. **Compute foreground contrast dynamically** (relative luminance calculation per WCAG 2.1): automatically select dark (`#111827`) or light (`#FFFFFF`) `textInverse` on top of the tenant's `actionPrimary` — never assume white text fits every brand yellow/mint.
3. Cache validated brand theme per `tenantId` in MMKV; fall back to default brand palette cleanly if fetch fails or token validation rejects.
4. Keep destructive/warning/success semantic tokens **brand-invariant** so a red-branded tenant never confuses neutral CTAs with destructive "Delete" alerts.

---

## 6. Performance Guardrails

- Memoize dynamic `StyleSheet.create` objects keyed by `colors` inside a lightweight `useThemedStyles(factory)` hook so style objects aren't rebuilt on every keystroke or scroll tick.
- Avoid reading `colors` inline in deeply nested FlashList cells when thousands of items render; pass resolved style objects or use Unistyles/C++ theme binding.
