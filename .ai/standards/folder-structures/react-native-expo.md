# Folder Structure Blueprint: React Native (Expo Router, TypeScript)

> **Scope:** Production Expo SDK 52+ app using Expo Router (file-based navigation), feature-first modules, secure storage, offline-aware server state, Hermes-friendly JS, and EAS Build/Update readiness.

---

## 1. Canonical Directory Tree

```text
mobile-expo/
├── app/                                      # THIN Expo Router screens & layouts ONLY
│   ├── (auth)/
│   │   ├── _layout.tsx
│   │   └── sign-in.tsx
│   ├── (tabs)/
│   │   ├── _layout.tsx                       # Tab bar config + safe-area/icons
│   │   ├── index.tsx                         # Home / dashboard route
│   │   ├── orders/
│   │   │   ├── index.tsx
│   │   │   └── [orderId].tsx                 # Deep-linkable dynamic route
│   │   └── settings.tsx
│   ├── +not-found.tsx
│   └── _layout.tsx                           # Root providers, SplashScreen, ErrorBoundary, Auth gate
├── src/
│   ├── config/
│   │   └── env.ts                            # Zod-validated EXPO_PUBLIC_* config (NO SECRETS!)
│   ├── core/
│   │   ├── api/
│   │   │   ├── http-client.ts                # Timeout, retry, refresh lock, Problem Details parser
│   │   │   └── query-client.ts               # TanStack Query + NetInfo onlineManager + persistence
│   │   ├── auth/
│   │   │   ├── token-store.ts                # expo-secure-store ONLY (never AsyncStorage!)
│   │   │   └── session.store.ts              # Zustand minimal client auth state
│   │   ├── telemetry/                        # Sentry/OTel with PII scrubbing
│   │   └── theme/                            # Tokens: colors (light/dark), spacing, typography
│   ├── components/
│   │   └── ui/                               # Safe-area Screen, Button, TextField, Empty/Error states
│   └── features/
│       └── orders/
│           ├── api/orders.queries.ts
│           ├── components/order-row.tsx      # Memoized row for FlashList
│           ├── hooks/use-create-order.ts     # Optimistic / offline queue + idempotency key
│           ├── schemas/order.schema.ts       # Zod runtime parsing of API responses
│           └── screens/orders-list.screen.tsx
├── assets/                                   # Fonts, icons, splash, adaptive-icon
├── tests/
│   ├── unit/
│   └── e2e/                                  # Maestro YAML flows
├── app.config.ts                             # Dynamic app config (bundle ID, permissions, plugins)
├── eas.json                                  # development / preview / production EAS profiles
└── package.json
```

---

## 2. Mobile Production & Security Rules

| Area | Mandatory Standard |
|---|---|
| **Token Storage** | Store access/refresh tokens strictly in **`expo-secure-store`** (iOS Keychain / Android Keystore). **Never `AsyncStorage`**. |
| **Public Env Vars** | `EXPO_PUBLIC_*` variables are extracted trivially from APK/IPA bundles — **zero secrets/private keys**. |
| **Virtualization** | Use `@shopify/flash-list` (with `estimatedItemSize`) or tuned `FlatList` for lists > 20 items; never `.map()` inside `ScrollView` for unbounded feeds. |
| **Safe Areas & Keyboard** | Wrap screens in `react-native-safe-area-context` + `KeyboardAvoidingView` (`react-native-keyboard-controller` preferred for complex forms). |
| **Offline & Mutations** | Generate client UUID `Idempotency-Key` before submitting offline/retried mutations; handle `NetInfo` offline banners and pull-to-refresh cleanly. |
| **Deep Links & Universal Links** | Validate route params via Zod before querying; verify auth before displaying deep-linked private screens. |
| **Permissions** | Request runtime permissions (camera, location, notifications) **just-in-time** with clear rationale, handle "denied permanently" gracefully. |
| **Animations** | Run gestures/animations via `react-native-reanimated` (UI thread worklets) and `react-native-gesture-handler`; respect `useReducedMotion()`. |

---

## 3. Verification Checklist

- [ ] `app/` files contain navigation wiring only; screen logic lives in `src/features/*/screens/`.
- [ ] Zero tokens or PII stored in unencrypted `AsyncStorage`.
- [ ] Tested on **both iOS and Android** (safe areas, notches, back button, keyboard, dark mode, dynamic font scaling).
- [ ] Lists use `FlashList`/`FlatList` with stable `keyExtractor` and memoized item components.
- [ ] `eas.json` separates `development`, `preview`, and `production` environments cleanly with Sentry source maps uploaded.
