# React Native Review Rubric

> **Purpose:** Review React Native (Expo & Bare CLI) PRs for secure storage, JS/UI-thread performance, list virtualization, offline resilience, deep-link security, iOS/Android parity, and store-release hygiene.  
> **Enforced by:** [../agents/mobile.md](../agents/mobile.md) and [../agents/reviewer.md](../agents/reviewer.md).

---

## 1. Security, Storage & Release Hygiene

| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `BLOCKER` | Access/refresh tokens, PINs, or secrets stored in `AsyncStorage` or unencrypted MMKV (`S6`) | Require `expo-secure-store` / Keychain / Keystore (`react-native-keychain`) |
| `BLOCKER` | Private API keys, signing secrets, or service credentials in `EXPO_PUBLIC_*` or bundled JS (`S12`) | Audit `app.config.ts`, `.env*`, and `EXPO_PUBLIC_*` references |
| `BLOCKER` | Committed `.jks`, `.keystore`, `.p12`, `.mobileprovision`, or Google services private keys | Verify `.gitignore` and `gitleaks` scan |
| `HIGH` | Unvalidated deep link / push notification payload navigating to arbitrary screens or external URLs | Require Zod schema + allowlisted routes/hosts before navigation |
| `HIGH` | `WebView` with unrestricted `originWhitelist={['*']}`, arbitrary JS injection, or `mixedContentMode="always"` | Restrict origin allowlist, disable unnecessary JS bridge, enforce HTTPS |
| `HIGH` | TLS pinning/verification bypass or logging tokens/PII via `console.log` / Sentry breadcrumbs | Check network client & crash-reporting scrubber config |
| `MEDIUM` | Overly broad OS permissions requested at startup without rationale or denial fallback | Verify just-in-time permission prompts + graceful denied UI |

---

## 2. Performance, Lists & Thread Hygiene

| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `BLOCKER` | Unbounded `.map()` inside `ScrollView` for API-backed lists/feeds (OOM & frame drops) | Require `FlashList` or tuned `FlatList` (`keyExtractor`, `estimatedItemSize`) |
| `HIGH` | Heavy JS-thread animations (`Animated` without `useNativeDriver: true`) or expensive sync loops blocking touch | Require `react-native-reanimated` worklets on UI thread (`transform`/`opacity`) |
| `HIGH` | Memory/listener leaks: uncleaned subscriptions, timers, WebSockets, GPS/camera watchers on unmount/background | Verify cleanup functions and `AppState` pause/resume hooks |
| `HIGH` | Infinite `401` token-refresh loop or concurrent duplicate refresh invalidating rotating refresh token | Verify single-flight refresh mutex + clean logout fallback on failure |
| `MEDIUM` | Missing inline-function/object stabilization causing entire `FlashList` cell re-renders | Inspect `renderItem` memoization and stable callbacks |
| `MEDIUM` | Uncached/oversized full-resolution images in lists | Use `expo-image` / `FastImage` with sized thumbnails & memory cap |
| `LOW` | Hermes incompatibility (unsupported dynamic `eval` or heavy Node polyfill bloat) | Check bundle export & Hermes warning log |

---

## 3. Platform Parity, Offline UX & Accessibility

| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `HIGH` | Missing safe-area insets (notch / home indicator / Android edge-to-edge) or broken keyboard avoidance | Test form screens on both iOS and Android with keyboard open |
| `HIGH` | Missing offline/timeout handling or non-idempotent retryable mutations (double orders/payments) | Verify timeout, offline banner, rollback on error, and `Idempotency-Key` |
| `HIGH` | Touch targets `< 44x44pt` (iOS) / `48x48dp` (Android) or missing `accessibilityRole`/`accessibilityLabel` | Inspect interactive pressables with VoiceOver/TalkBack semantics |
| `MEDIUM` | Fixed heights clipping text under OS Dynamic Type / large font scaling | Verify flexible layouts and `allowFontScaling` compatibility |
| `MEDIUM` | Android hardware back button ignored in custom modals/wizards | Check `BackHandler` / navigation stack integration |
| `LOW` | Hardcoded platform-only shadows/fonts breaking visual consistency | Use semantic theme tokens + `Platform.select` |
| `NIT` | Minor haptic/spacing polish | Non-blocking |

---

## 4. Required Verification Evidence

- [ ] `tsc --noEmit`, `eslint`, and RNTL unit/component tests pass.
- [ ] JS bundle export succeeds under Hermes (`npx expo export` or Metro release bundle).
- [ ] Tested on both iOS and Android (or explicitly flagged if simulator/device unavailable).
- [ ] Auth storage, deep links, offline/error states, safe areas, and keyboard behavior confirmed.
