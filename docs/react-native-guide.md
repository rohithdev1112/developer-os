# React Native Engineering Guide (Expo & Bare CLI)

Production standards for iOS and Android applications built with **React Native**, **TypeScript strict mode**, and **Hermes** (supporting both Expo managed/dev-client workflows and Bare CLI).

---

## 1. Platform Defaults

- **JS Engine:** Hermes enabled on both iOS and Android (New Architecture compatible).
- **Navigation:** Expo Router (Expo) or React Navigation typed stacks with deep-link/universal-link schema validation (`https://app.example.com/...` verified via Apple AASA & Android Asset Links).
- **Lists:** Use **FlashList** (or carefully tuned `FlatList` with `getItemLayout`, stable `keyExtractor`, memoized rows) for dynamic lists > 20 items. Never render dynamic collections inside `ScrollView`.
- **Styling:** Semantic design tokens, dynamic font scaling awareness (test at `1.3x`–`1.5x` accessibility font scale), and consistent safe-area insets (`react-native-safe-area-context`).

---

## 2. Security & Storage Rules

| Storage Need | Approved Solution | Forbidden |
|---|---|---|
| Access token, refresh token, PIN hash, DB encryption key | `expo-secure-store` or `react-native-keychain` | `AsyncStorage`, plain MMKV, Redux persist unencrypted |
| Offline structured records | SQLite / WatermelonDB / SQLCipher | Giant JSON blobs in `AsyncStorage` |
| Non-sensitive UI flags | MMKV | Storing PII/secrets |

- **Zero hardcoded secrets:** Anything bundled in JS/IPA/APK is publicly extractable. Store only public publishable keys in app config; proxy privileged calls through your backend API.
- **Transport Security:** HTTPS/TLS 1.3 only; disable cleartext traffic in release builds (Android `usesCleartextTraffic="false"`, iOS ATS enforced).
- **Logout Cleanup:** Revoke server refresh token, clear Keychain/SecureStore, reset TanStack Query cache, and wipe tenant-scoped local SQLite rows/temp files.
- **Sensitive Screens:** Blur/hide app-switcher snapshots and enable `FLAG_SECURE` on Android for banking/billing/PIN screens.

---

## 3. Resilience, Keyboard & Offline UX

- **Safe Area & Keyboard Avoidance:** Wrap forms in `KeyboardAvoidingView` (or `react-native-keyboard-controller`) handling both iOS notches/home indicators and Android gesture/edge-to-edge navigation bars.
- **Offline-First Behavior:** Detect connectivity transitions cleanly via `NetInfo` + actual request error handling (never assume `isConnected === true` means internet works). Surface clear offline banner and pending sync count. See [Offline-First Mobile Architecture](../architecture/offline-first-mobile.md).
- **Permissions:** Request camera, location, notifications, and photos **just-in-time** with clear rationale UI before OS prompt; handle permanent denial gracefully with a button linking to OS Settings.
- **Error Boundaries & Crash Reporting:** Wrap root and major navigator branches with Error Boundaries; integrate Sentry/Crashlytics with PII scrubbing and automated source-map upload during CI builds.

---

## 4. Performance Engineering

- Profile on **mid-tier physical Android devices** in **release mode** (`--variant release`), never judge smoothness from iOS Simulator debug builds.
- Keep animations on the UI thread with **Reanimated** (`useAnimatedStyle`, `transform`/`opacity` only) and `Gesture Handler`—avoid animating layout props on the JS thread.
- Optimize images with `expo-image` / `react-native-fast-image` (disk/memory caching, explicit width/height, WebP/AVIF sizing).
- Guard expensive native work with `InteractionManager` / transitions so navigation pushes stay responsive at `60 fps`.

---

## 5. Testing & Release Pipeline

- **Unit/Component:** Jest + React Native Testing Library (user behavior + a11y labels, not snapshot spam).
- **E2E Flows:** Maestro / Detox covering login, token refresh, critical core journey, offline retry, and logout.
- **Release Builds:** Automated EAS Build / Fastlane signed via protected CI secrets (never commit `.keystore`, `.p12`, or provisioning profiles). Use OTA updates (`expo-updates`) **only** for compatible JS/asset patches—native changes always go through full store review.

See [React Native Release Checklist](../checklists/react-native-release.md) and [React Native Security](../.ai/react-native/security.md).
