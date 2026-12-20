# Context Loader: React Native (Expo & Bare CLI)

> **Purpose:** Compact, high-signal AI context loader for cross-platform iOS/Android mobile development.  
> **Deep blueprint:** [../stack/react-native.md](../stack/react-native.md) | **Rules:** [security.md](../rules/security.md), [typescript.md](../rules/typescript.md), [react-native.md](../rules/react-native.md), [performance.md](../rules/performance.md).

---

## Active Invariants (Always Enforce)

- **Secure storage:** Tokens/credentials **only** in OS Keychain / Android Keystore (`expo-secure-store` or `react-native-keychain`). Never `AsyncStorage` or unencrypted MMKV.
- **Public bundle reality:** Zero private API keys or admin secrets in JS or `EXPO_PUBLIC_*`. Enforce HTTPS/TLS (no cleartext in release).
- **Deep links & permissions:** Treat deep links as untrusted input (validate params + auth state). Request camera/location/notification permissions contextually, never on cold launch.
- **UI & Layout:** Handle `SafeAreaInsets`, `KeyboardAvoidingView` / keyboard-controller, `44pt`/`48dp` minimum touch targets, Dynamic Type scaling, `accessibilityRole`/`accessibilityLabel`, dark mode, and all states (`loading`/`empty`/`error`/`offline`/`success`).
- **Lists & Animation:** `FlashList` / tuned `FlatList` for lists > 20 items (never large `.map()` in `ScrollView`). UI-thread animations via `react-native-reanimated` + `useReducedMotion()`.
- **Offline resilience:** Explicit timeout, retry with backoff, idempotent outbox for offline field/CRM/ERP mutations, listener cleanup on unmount.

---

## Pre-Finish Verification

- `tsc --noEmit` + `eslint` + unit/component tests pass.
- Smoke-tested on **both iOS and Android** (small viewport, keyboard open, offline toggle, dark mode, large font scale).
- Maestro critical flow tests verified when touching auth, checkout, or offline sync.
