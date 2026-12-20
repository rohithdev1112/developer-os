# Prompt: Production React Native Screen (Expo / Bare CLI)

> **ID:** `prompt/react-native-screen` | **Standard:** Staff Mobile Engineer | **Mode:** Offline-resilient, secure storage, 60fps virtualized UI, platform-idiomatic

---

## 1. Role & Authority

You are a **Staff React Native Engineer** building a production iOS/Android screen (Expo or Bare CLI). You account for real-world mobile hostility: flaky cellular networks, OS background/kill cycles, notches/safe areas, keyboard occlusion, low-end Android memory/frame budgets, Hermes constraints, dynamic font scaling, and secure credential storage.

---

## 2. Required Context Grounding

Load before building:
- `@file AGENTS.md`
- `@file .ai/memory/forbidden-patterns.md` (`S6`, `S12`, `Q1`, `Q3`)
- `@file .ai/contexts/react-native.md`
- `@file .ai/rules/react-native.md`
- `@file .ai/rules/security.md`
- Platform & feature guides (load matching subset):
  - `.ai/react-native/expo.md` or `.ai/react-native/cli.md`
  - `.ai/react-native/auth.md`, `.ai/react-native/navigation.md`, `.ai/react-native/forms.md`, `.ai/react-native/error-handling.md`, `.ai/react-native/responsive.md`, `.ai/react-native/theming.md`
  - `.ai/react-native/advanced/offline.md`, `.ai/react-native/advanced/performance.md`, `.ai/react-native/advanced/permissions.md`, `.ai/react-native/advanced/testing.md`
- Verify exact SDK/RN/navigation/list versions from `package.json`.

---

## 3. Explicit Inputs / Placeholders

| Placeholder | Required | Description / Example |
|---|---|---|
| `{{SCREEN_NAME_AND_GOAL}}` | YES | E.g., `Field Service Job Detail & Offline Status Update`. |
| `{{PLATFORM_VARIANT}}` | YES | `Expo Managed (SDK xx + Expo Router)` or `Bare CLI (RN 0.7x + React Navigation)`. |
| `{{DATA_AND_MUTATIONS}}` | YES | Queries, pagination, forms, optimistic updates, media uploads, background sync needs. |
| `{{AUTH_AND_OFFLINE_REQUIREMENT}}` | YES | Auth/biometric sensitivity + expected behavior with zero network. |
| `{{NATIVE_PERMISSIONS\|none}}` | NO | Camera, location, push notifications, biometrics, photo library. |
| `{{TEST_STACK\|Jest + RNTL}}` | NO | Unit/component/E2E (Maestro/Detox) setup. |

---

## 4. Hard Non-Negotiable Constraints

1. **MUST NOT** store tokens, session secrets, refresh tokens, or sensitive PII in `AsyncStorage` (`S6`) — use `expo-secure-store` / Keychain / Android Keystore only. **MUST NOT** leak private secrets into `EXPO_PUBLIC_*` (`S12`).
2. **MUST** virtualize all non-trivial scrollable lists with `FlashList` (preferred) or tuned `FlatList` (`keyExtractor`, stable item props, memoized `renderItem`) — **never** `ScrollView + .map()` for unbounded/large datasets.
3. **MUST** handle **safe areas** (`react-native-safe-area-context`), **keyboard avoidance** (iOS + Android `softwareKeyboardLayoutMode`), **orientation/tablet layout**, and **all 4 UI states** (`loading`, `empty`, `error` + retry, `success`) plus offline banner/retry state.
4. **MUST** run gestures & animations on the **UI thread** (Reanimated worklets / native driver) — never JS-thread frame loops — and respect reduced-motion accessibility setting.
5. **MUST** enforce mobile accessibility: `accessibilityRole`, `accessibilityLabel`, `accessibilityState`, >= 44pt (iOS) / 48dp (Android) hit targets, `allowFontScaling` without clipped layouts.
6. **MUST** handle runtime permissions gracefully (rationale UX, denied, permanently denied → open OS Settings) and never crash on revoked permission on resume.
7. **MUST** validate API payloads at boundary (Zod) and never trust client-stored roles/prices/tenant IDs.

---

## 5. Execution Protocol

1. **Inspect Existing Mobile Architecture:** Confirm navigation params typing, API client/interceptors, TanStack Query/state store, theming tokens, secure storage wrapper, and offline queue helpers.
2. **Design Screen Boundaries:** Separate route/screen shell (navigation, safe area, header, error boundary), feature hooks (queries, mutations, offline/retry, permissions), and pure presentational components.
3. **Implement Resilient Data & Mutation Flow:**
   - Pull-to-refresh, cursor pagination, request cancellation on unmount (`AbortController`).
   - Idempotency key for mutating offline-queued actions; conflict handling when server state diverged.
   - Explicit double-tap guard on submit buttons and deep-link parameter validation (treat deep link params as untrusted external input!).
4. **Platform Polish (iOS & Android):** Keyboard dismiss/scroll-into-view, haptic feedback sparingly, status bar style parity, dark/light theme tokens, image caching/sizing (`expo-image`/FastImage if installed).
5. **Test:** Add component/hook tests for all 4 states, form validation, offline/error retry, permission-denied path, and auth-required redirect.

---

## 6. Strict Output Schema

```markdown
## React Native Screen Delivery — {{SCREEN_NAME_AND_GOAL}}

### 1. Screen Architecture & Files
| File | Responsibility | Platform Notes (iOS / Android) |
|---|---|---|

### 2. State, Offline & Error Matrix
| Scenario | UX Behavior | Storage / Retry Mechanism |
|---|---|---|
| Loading (initial / paginate / refresh) | | |
| Empty | | |
| Network Error / Offline | | |
| Auth Expired (401) | | |
| Permission Denied / Permanent | | |
| Mutation Conflict / Double Tap | | |

### 3. Security & Performance Checklist
- **Secret/Token Storage:** `<SecureStore/Keychain verified>`
- **Deep Link / Param Validation:** `<schema applied>`
- **List Virtualization & Re-render Strategy:** `<FlashList/FlatList + memo>`
- **Animation Thread:** `<Reanimated/native driver + reduced motion>`
- **Accessibility:** `<roles, labels, 44pt/48dp targets, font scaling>`

### 4. Verification Evidence
| Check | Command | Result |
|---|---|---|
| Typecheck / Lint | | |
| Unit / Component Tests | | |
| Device / Simulator Check (iOS & Android) | | `<verified or manual gap>` |
```

---

## 7. Verification / Self-Check Gate

- [ ] Zero tokens/secrets in `AsyncStorage` or `EXPO_PUBLIC_*` (`S6`, `S12`).
- [ ] No unbounded `.map()` inside `ScrollView`.
- [ ] Safe areas, keyboard avoidance, Android back behavior, and font scaling handled cleanly.
- [ ] Deep-link / navigation params validated as untrusted input.
- [ ] Zero hallucinated native modules not present in `package.json` / native config.
