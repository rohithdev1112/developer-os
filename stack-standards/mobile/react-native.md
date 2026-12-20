# React Native Stack Standard

> **Authority:** Inherits [base-contract.md](../../.ai/standards/base-contract.md), [Standards Index](../../.ai/standards/README.md), and [AGENTS.md](../../AGENTS.md).  
> **Scope:** Cross-platform iOS & Android React Native applications (New Architecture: Fabric + TurboModules + Bridgeless, Hermes, strict TypeScript). Applies equally to Expo and Bare CLI workflows.  
> **Canonical Refs:** [react-native rule](../../.ai/rules/react-native.md) · [folder-structure.md](../../.ai/react-native/folder-structure.md) · [navigation.md](../../.ai/react-native/navigation.md) · [state-management.md](../../.ai/react-native/state-management.md) · [api.md](../../.ai/react-native/api.md) · [auth.md](../../.ai/react-native/auth.md) · [security.md](../../.ai/react-native/security.md) · [performance.md](../../.ai/react-native/advanced/performance.md) · [offline.md](../../.ai/react-native/advanced/offline.md)

---

## 1. Folder Structure

```text
mobile-app/
├── src/
│   ├── config/
│   │   └── env.ts                      # Schema-validated public env config (NO secrets)
│   ├── core/
│   │   ├── api/                        # HTTP client, timeout/retry, token-refresh mutex
│   │   ├── auth/                       # Hardware-backed token store + session state
│   │   ├── storage/                    # Non-secret encrypted cache / offline queue
│   │   ├── telemetry/                  # Crash/perf SDK with PII scrubbing
│   │   └── theme/                      # Design tokens (light/dark, spacing, type scale)
│   ├── components/
│   │   └── ui/                         # Safe-area Screen, Button, Input, State views
│   └── features/
│       └── <feature>/
│           ├── api/                    # Server-state queries & mutation hooks
│           ├── components/             # Memoized feature widgets & list rows
│           ├── hooks/                  # Feature orchestration & offline outbox hooks
│           ├── schemas/                # Runtime API & deep-link param schemas
│           ├── screens/                # Screen composition (all 5 UI states)
│           └── index.ts                # Public feature export boundary
├── tests/
│   ├── unit/                           # Jest + React Native Testing Library
│   └── e2e/                            # Maestro / Detox flows
├── tsconfig.json                       # Strict TypeScript baseline
└── package.json                        # Pinned versions + lockfile
```

- Feature modules `MUST` remain self-contained vertical slices; cross-feature imports `MUST` pass through the sibling feature's `index.ts`.
- Variant-specific layout rules live in [expo.md](./expo.md) (CNG + `app/` router) and [react-native-cli.md](./react-native-cli.md) (`ios/`, `android/`, `src/app/`).

---

## 2. Naming Convention

| Artifact | Convention | Example Pattern |
|---|---|---|
| Feature & utility files | `kebab-case` with role suffix | `orders-list.screen.tsx`, `token-store.ts` |
| Components & screens | `PascalCase` matching default/named role | `OrdersListScreen`, `OrderRow` |
| Hooks | `camelCase` starting with `use` | `useCreateOrder`, `useNetworkStatus` |
| Query/mutation factories | `<domain>.queries.ts` / structured key arrays | `orders.queries.ts` |
| Runtime schemas | `<domain>.schema.ts` | `order.schema.ts` |
| Theme tokens | Semantic role names (never raw hex) | `surface.primary`, `text.muted` |
| Test IDs | `screen.element.action` (dot-delimited) | `orders.submit.button` |

- TypeScript strictness (`strict`, `noUncheckedIndexedAccess`, zero `any`) `MUST` match [typescript rule](../../.ai/rules/typescript.md).

---

## 3. Architecture

- **New Architecture & Hermes:** Apps `MUST` target Hermes and the New Architecture (Fabric, TurboModules, Bridgeless); audit every native dependency for compatibility before adding or upgrading.
- **State separation:** Keep **server state** (TanStack Query / equivalent with NetInfo online awareness), **client/UI state** (lightweight store such as Zustand), and **sensitive credentials** (Keychain/Keystore) strictly separated. Never mirror API responses into global UI stores.
- **Thin navigation layers:** Route/navigator definitions `MUST` only wire typed params, guards, and screen imports; feature logic lives in `src/features/<feature>/screens/`.
- **Mandatory screen states:** Every data-driven screen `MUST` explicitly handle `loading`, `empty`, `error` (with retry), `offline`, and `success` states.
- **Safe areas & keyboards:** Every screen `MUST` respect notches, Dynamic Island, system gesture bars (`useSafeAreaInsets`), and keyboard avoidance/dismissal on forms per [forms.md](../../.ai/react-native/forms.md) and [responsive.md](../../.ai/react-native/responsive.md).
- **Offline & idempotency:** Mutating requests designed for flaky mobile networks `MUST` carry client-generated `Idempotency-Key` UUIDs, explicit timeouts, bounded exponential backoff, and conflict/failure UI per [offline.md](../../.ai/react-native/advanced/offline.md).
- **Token-refresh serialization:** HTTP clients `MUST` serialize concurrent `401` token refreshes behind a single mutex so parallel requests do not race and invalidate rotating refresh tokens.
- **Lifecycle cleanup:** Every `AppState`, `NetInfo`, keyboard, push notification, Bluetooth, and location listener `MUST` unsubscribe on unmount.

Cross-references: [error-handling.md](../../.ai/react-native/error-handling.md) · [theming.md](../../.ai/react-native/theming.md) · [native-modules.md](../../.ai/react-native/native-modules.md) · [deep-links.md](../../.ai/react-native/advanced/deep-links.md) · [notifications.md](../../.ai/react-native/advanced/notifications.md)

---

## 4. Security Rules

- **Hardware-backed token storage:** Access/refresh tokens, PINs, and encryption keys `MUST` reside exclusively in OS Keychain / Android Keystore (`expo-secure-store` or `react-native-keychain`). Storing tokens in `AsyncStorage` or unencrypted MMKV is strictly forbidden.
- **Zero private secrets in app bundles:** Public env variables and JS bundles are trivially extracted from IPA/APK binaries. API secrets, admin keys, and signing credentials `MUST` stay strictly on the backend.
- **TLS & cleartext ban:** Release builds `MUST` enforce HTTPS with ATS enabled on iOS and cleartext traffic disabled on Android.
- **Deep link validation:** Universal links, App Links, and custom schemes `MUST` be treated as untrusted input: validate params via strict schemas, confirm auth state, and verify tenant scope before navigating or mutating.
- **Biometrics bound to keys:** Biometric authentication `MUST` unlock hardware-backed Keychain/Keystore secrets rather than gating access solely on a JS boolean result.
- **Privacy & app switcher:** Mask/blur sensitive financial, health, or PII screens when backgrounded; strip `console.log` and redact tokens/PII from crash telemetry breadcrumbs.
- **Contextual permissions:** Request camera, location, contacts, and notification permissions just-in-time with clear user rationale — never on cold launch — and handle permanent denial gracefully per [permissions.md](../../.ai/react-native/advanced/permissions.md).
- **Logout hygiene:** Sign-out `MUST` revoke server session/refresh token, wipe Keychain/Keystore entries, clear persisted query caches, and reset navigation history.

Cross-references: [security.md](../../.ai/react-native/security.md) · [owasp-top10.md](../../.ai/security/owasp-top10.md) · [secrets.md](../../.ai/security/secrets.md)

---

## 5. Performance Rules

- **Virtualized lists:** Lists exceeding 20 items `MUST` use `FlashList` (with accurate `estimatedItemSize`) or tuned `FlatList` with stable `keyExtractor` and memoized row components. Never render unbounded feeds using `.map()` inside `ScrollView`.
- **Render stability:** Avoid inline object/function literals passed into hot list row props; isolate fast-changing state to leaf components.
- **UI-thread animations:** Gestures and transitions `MUST` run on the UI thread via Reanimated worklets and Gesture Handler, respecting the OS reduced-motion setting (`useReducedMotion()`).
- **Image discipline:** Resize images server/CDN-side to rendered dimensions, specify explicit width/height, and use aggressive native caching (`expo-image` or equivalent); never load 4K originals into thumbnails.
- **Bundle & startup:** Keep JS bundles lean; avoid heavy polyfills or full utility libraries; defer non-critical SDK initialization until after first frame renders.
- **Accessibility & layout:** Provide `>= 44x44pt` (iOS) / `>= 48x48dp` (Android) touch targets, semantic accessibility roles/labels, dark mode support, and Dynamic Type / font-scale resilience without clipped text.

Cross-references: [advanced/performance.md](../../.ai/react-native/advanced/performance.md) · [accessibility-wcag.md](../../.ai/ui-ux/accessibility-wcag.md)

---

## 6. Testing Rules

- Logic, schemas, formatters, offline reducers, and hooks `MUST` have deterministic Jest + React Native Testing Library unit tests covering success, error, empty, and offline paths.
- Critical user journeys (auth, checkout/submit, deep link, offline retry, permission denial) `MUST` have automated E2E flows (Maestro or Detox) running against release-like builds.
- Manual/device matrix `MUST` verify both **iOS** and **Android**, including small viewport (`<= 360dp`), notch/edge-to-edge safe areas, dark mode, large font scale, and Android hardware back navigation.
- Release builds (Hermes bytecode, R8/ProGuard shrinking enabled) `MUST` be smoke-tested prior to store upload — never ship untested debug-only checks.

Cross-references: [advanced/testing.md](../../.ai/react-native/advanced/testing.md) · [testing-standards.md](../../.ai/standards/testing-standards.md)

---

## 7. Code Review Checklist

- [ ] Zero tokens, secrets, or sensitive PII stored in `AsyncStorage` or unencrypted storage; zero private keys in public env/JS.
- [ ] All five UI states (`loading`, `empty`, `error`, `offline`, `success`) implemented on data-driven screens.
- [ ] Safe-area insets and keyboard handling verified on both iOS and Android form screens.
- [ ] Lists `> 20` items use `FlashList`/`FlatList` with stable keys and memoized rows; no inline churn props.
- [ ] Animations run on UI thread and honor reduced-motion preference.
- [ ] Deep-link params validated and auth-gated; permissions requested contextually with denied fallback.
- [ ] All listeners/subscriptions cleaned up on unmount; logout wipes tokens and cached server state.
- [ ] Accessibility labels, roles, touch-target sizes (`44pt`/`48dp`), dark mode, and large font scale checked.

---

## 8. Common Mistakes

| Mistake | Impact | Required Prevention |
|---|---|---|
| Storing JWTs/refresh tokens in `AsyncStorage` | Plaintext token extraction on rooted/backed-up devices | Use Keychain / Android Keystore exclusively |
| Embedding API secrets in `EXPO_PUBLIC_*` / JS bundle | Trivial reverse-engineering and credential abuse | Proxy sensitive calls through authenticated backend |
| Rendering long lists via `.map()` inside `ScrollView` | Frame drops, high memory usage, OOM crash on low-end Android | Mandate `FlashList` / `FlatList` virtualization |
| Parallel `401` refreshes without a mutex | Rotating refresh token race logs user out randomly | Serialize refreshes through single shared promise |
| Shipping only debug-build tests | R8/ProGuard strips reflection classes; release crashes immediately | Test signed release APK/AAB & IPA before submission |
| Requesting all permissions on cold launch | High permanent-denial rates and store review rejections | Request just-in-time with clear rationale UI |
| Ignoring font scaling and safe areas | Clipped controls on Dynamic Island / large text devices | Enforce `useSafeAreaInsets` and test `fontScale` |

---

## 9. AI Instructions

1. `MUST` inspect `package.json`, existing `src/core/`, `../../.ai/rules/react-native.md`, and the matching workflow doc ([expo.md](./expo.md) or [react-native-cli.md](./react-native-cli.md)) before editing.
2. `MUST` enforce hardware-backed secure storage, schema validation on API/deep-link inputs, explicit error/offline/empty/loading states, and list virtualization on the first pass.
3. `MUST NOT` generate `AsyncStorage` token storage, hardcoded secrets, unbounded `ScrollView` lists, uncleaned listeners, or cold-launch permission prompts.
4. `MUST` verify New Architecture compatibility before introducing any native dependency.
5. `MUST` preserve strict TypeScript types with zero `any` and keep feature modules decoupled behind `index.ts`.
6. `MUST` run typecheck, lint, unit tests, and note platform-specific device/release verifications remaining.

---

## 10. Production Checklist

- [ ] Signed release builds tested on physical iOS and Android devices (Hermes on, R8/ProGuard verified).
- [ ] Cleartext HTTP disabled in release; TLS/ATS enforced; privacy manifests / Data Safety disclosures up to date.
- [ ] Crash reporting (Sentry/Crashlytics) active with source maps, dSYMs, and R8 `mapping.txt` uploaded and PII scrubbing verified.
- [ ] All `console.log` statements and debug/dev-menu flags stripped from release bundles.
- [ ] Logout flow verified to revoke remote sessions and clear Keychain/Keystore + persisted query caches.
- [ ] Offline recovery, slow-network timeout, force-update / min-supported-version banner, and deep links verified end-to-end.
- [ ] Store review guidelines satisfied for both platforms per [app-store.md](../../.ai/react-native/advanced/app-store.md) and [play-store.md](../../.ai/react-native/advanced/play-store.md).
