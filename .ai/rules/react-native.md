# Rule: React Native Standards (Expo & Bare CLI)

> **Scope:** iOS and Android mobile apps built with React Native (Expo SDK 52+ / Bare CLI, New Architecture).  
> **Companion:** [../react-native/expo.md](../react-native/expo.md), [../react-native/cli.md](../react-native/cli.md), [security.md](./security.md).

---

## 1. Security & Storage Rules (`MUST`)

- **Secrets & tokens:** Store access/refresh tokens, PINs, and encryption keys **exclusively** in OS Keychain / Android Keystore via `expo-secure-store` or `react-native-keychain`. **Never** store tokens in `AsyncStorage` or MMKV unencrypted.
- **No private secrets in bundles:** `EXPO_PUBLIC_*` and JS code are trivially extracted from APK/IPA binaries. Keep API secrets, signing keys, and third-party admin tokens strictly on the backend.
- **HTTPS / TLS everywhere:** Disable cleartext HTTP traffic in release builds (Android `usesCleartextTraffic="false"`, iOS ATS enforced).
- **Deep link validation:** Treat universal links / app schemes as untrusted external input; validate route params, auth state, and tenant scope before navigating or mutating.
- **Biometrics:** Always pair biometric unlock (`LocalAuthentication`) with Keychain/Keystore hardware-backed keys — never gate security solely on a JS boolean returned by `authenticateAsync()`.
- **Screen privacy:** Blur/hide sensitive banking, billing, or PII screens in the OS app switcher where required.

---

## 2. Performance, Lists & UX Rules

### DO (`MUST`)
- **Virtualized lists:** Use `FlashList` (with accurate `estimatedItemSize`) or tuned `FlatList` for lists `> 20` items. Never render large feeds inside `.map()` within a `ScrollView`.
- **Safe areas & keyboard:** Handle notches, Dynamic Island, and home indicators (`SafeAreaView` / `useSafeAreaInsets`), plus `KeyboardAvoidingView` or `react-native-keyboard-controller` on every form screen.
- **Offline & flaky networks:** Handle offline banners, request timeouts, retry-with-backoff, and idempotent outbox sync for field/CRM/ERP mutations. Persist query cache safely (excluding sensitive secrets).
- **60/120fps animations:** Drive gestures and transitions on the UI thread with `react-native-reanimated` + `react-native-gesture-handler`; respect OS reduced-motion setting (`useReducedMotion()`).
- **Touch targets & a11y:** Minimum `44x44pt` (iOS) / `48x48dp` (Android) hit targets, `accessibilityRole`, `accessibilityLabel`, and Dynamic Type / font scaling support.
- **Clean up listeners/subscriptions:** Cancel `AppState`, `NetInfo`, keyboard, push notification, and location subscriptions on unmount.

### DON'T (`MUST NOT`)
- Never pass inline object/function literals inside hot `FlashList` `renderItem` props without memoizing row components.
- Never load full-resolution 4K images into tiny avatars; use `expo-image` / CDN resizing with caching and explicit dimensions.
- Never ship `console.log` statements or unredacted PII to Crashlytics/Sentry breadcrumbs.
- Never request invasive OS permissions (camera, location, contacts, notifications) on cold app launch; ask contextually with clear rationale.

---

## 3. Canonical Screen Checklist
1. Handles `loading`, `empty`, `error` (retry), `offline`, and `success` states.
2. Uses `useSafeAreaInsets` + handles keyboard dismissal and next-field focus.
3. Tested on both **iOS** and **Android** (including small screen width `<= 360dp`, dark mode, and large font scale).
4. Release build tested (Hermes enabled, ProGuard/R8 verified) before store submission.
5. Error boundary catches render crashes and reports sanitized telemetry.
