# Expo Stack Standard

> **Authority:** Inherits [base-contract.md](../../.ai/standards/base-contract.md), [Standards Index](../../.ai/standards/README.md), and [AGENTS.md](../../AGENTS.md), plus shared cross-platform rules in [react-native.md](./react-native.md).  
> **Scope:** Expo SDK 52+ managed/CNG production apps using Expo Router, Development Builds (`expo-dev-client`), dynamic `app.config.ts`, Config Plugins, and EAS Build/Submit/Update.  
> **Canonical Refs:** [expo.md](../../.ai/react-native/expo.md) · [react-native-expo layout](../../.ai/standards/folder-structures/react-native-expo.md) · [navigation.md](../../.ai/react-native/navigation.md) · [release.md](../../.ai/react-native/advanced/release.md) · [app-store.md](../../.ai/react-native/advanced/app-store.md) · [play-store.md](../../.ai/react-native/advanced/play-store.md)

---

## 1. Folder Structure

```text
mobile-expo/
├── app/                                # THIN Expo Router routes & layouts ONLY
│   ├── _layout.tsx                     # Root providers, SplashScreen, ErrorBoundary, auth gate
│   ├── +not-found.tsx                  # Unmatched deep-link fallback route
│   ├── (auth)/
│   │   ├── _layout.tsx
│   │   └── sign-in.tsx
│   └── (tabs)/
│       ├── _layout.tsx                 # Tab bar config + safe-area/icons
│       ├── index.tsx
│       └── <feature>/
│           ├── index.tsx
│           └── [id].tsx                # Validated dynamic deep-link route
├── plugins/                            # Local Expo Config Plugins (declarative native edits)
├── src/
│   ├── config/
│   │   └── env.ts                      # Zod-validated EXPO_PUBLIC_* config (NO secrets)
│   ├── core/
│   │   ├── api/                        # HTTP client + TanStack Query + NetInfo manager
│   │   ├── auth/                       # expo-secure-store token store + session store
│   │   ├── telemetry/                  # Sentry/OTel with PII scrubbing
│   │   └── theme/                      # Semantic design tokens (light/dark)
│   ├── components/
│   │   └── ui/                         # Shared safe-area UI primitives
│   └── features/
│       └── <feature>/
│           ├── api/
│           ├── components/
│           ├── hooks/
│           ├── schemas/
│           └── screens/
├── assets/                             # Icons, adaptive-icon, splash, fonts
├── tests/
│   ├── unit/                           # Jest + RNTL
│   └── e2e/                            # Maestro YAML flows
├── app.config.ts                       # Dynamic multi-variant Expo config
├── eas.json                            # development / preview / production profiles
└── package.json
```

- `ios/` and `android/` `MUST` be treated as generated CNG build artifacts and excluded via `.gitignore` (never hand-edited).
- Route files under `app/` `MUST` contain only navigation wiring, param validation, and thin screen imports; business/UI logic lives in `src/features/*/screens/`.

---

## 2. Naming Convention

| Artifact | Convention | Example Pattern |
|---|---|---|
| Expo Router route files | Lowercase `kebab-case`, `(group)`, `[param]` | `(tabs)/orders/[orderId].tsx` |
| Special router files | Expo Router reserved prefixes | `_layout.tsx`, `+not-found.tsx` |
| Config plugins | `with<Capability>.ts` inside `plugins/` | `withAndroidSecurityNetworkConfig.ts` |
| App variants | `development`, `staging`, `production` | `APP_VARIANT=staging` |
| EAS profiles | Match release channels 1:1 | `development`, `preview`, `production` |
| Public env variables | `EXPO_PUBLIC_` prefix (non-secret ONLY) | `EXPO_PUBLIC_API_URL` |
| Feature modules | Same as [react-native.md](./react-native.md) | `orders-list.screen.tsx` |

- Bundle IDs, Android package names, and URL schemes `MUST` be variant-isolated (e.g., `.dev`, `.staging`, production base) so all environments install side-by-side safely.

---

## 3. Architecture

- **Development Builds over Expo Go:** Expo Go is restricted strictly to throwaway prototyping. Production development `MUST` use `expo-dev-client` custom dev builds matching exact native modules, Hermes flags, and New Architecture configuration.
- **Continuous Native Generation (CNG):** Every native modification (ATS, network security config, entitlements, Gradle flags, Pod settings, Info.plist privacy reasons) `MUST` be declared via `app.config.ts` and custom Expo Config Plugins so `prebuild --clean` stays deterministic and upgrade-safe.
- **Dynamic multi-environment config:** Projects `MUST` use `app.config.ts` (not hardcoded single-env `app.json`) to resolve app name, bundle/package ID, deep-link host, associated domains, and plugins by `APP_VARIANT`.
- **Fingerprint runtime versioning:** OTA updates (EAS Update) `MUST` use `runtimeVersion` policy `fingerprint` (or equivalent strict native hash) so JS bundles containing incompatible native calls cannot crash older store binaries.
- **Safe OTA scope:** EAS Update `MUST` ship JS/asset-only fixes and backward-compatible feature flags; any native dependency, permission, plugin, or SDK upgrade `MUST` trigger a new store binary build and runtime version.
- **Channel isolation:** `development`, `preview`/`staging`, and `production` update channels `MUST` remain strictly isolated with staged rollout percentages for production updates.

Cross-references: [react-native.md](./react-native.md) · [deep-links.md](../../.ai/react-native/advanced/deep-links.md) · [release.md](../../.ai/react-native/advanced/release.md)

---

## 4. Security Rules

- **Secure token persistence:** Tokens and secrets `MUST` use `expo-secure-store` (iOS Keychain / Android Keystore) with restrictive accessibility options — never `AsyncStorage`.
- **Public env discipline:** Treat every `EXPO_PUBLIC_*` variable as plaintext public metadata visible inside the shipped APK/IPA; store zero private API keys, webhook secrets, or admin tokens there.
- **iOS privacy manifests & Android backup:** Declare `privacyManifests` accurately in `app.config.ts` (e.g., `NSPrivacyAccessedAPITypes`), set `usesNonExemptEncryption` accurately, and disable `android.allowBackup` unless an encrypted backup policy is explicitly approved.
- **Verified Universal/App Links:** Prefer HTTPS `associatedDomains` (iOS) and `autoVerify: true` intent filters (Android) over custom schemes that any third-party app can hijack.
- **Network security config:** Use a Config Plugin to block cleartext HTTP traffic in release Android builds and keep iOS ATS strictly enabled.
- **OTA integrity:** Restrict EAS Update publishing permissions to protected CI workflows; enable code-signing for OTA updates when compliance/risk posture requires it.
- **Build secrets:** Store service account keys, signing credentials, and Sentry tokens exclusively in EAS Secrets / CI secret stores — never in `app.config.ts`, `eas.json`, or git.

Cross-references: [security.md](../../.ai/react-native/security.md) · [secrets.md](../../.ai/security/secrets.md) · [supply-chain.md](../../.ai/security/supply-chain.md)

---

## 5. Performance Rules

- **New Architecture & Hermes:** Keep `newArchEnabled: true` and Hermes active; validate every third-party plugin/library against Expo SDK compatibility (`npx expo-doctor`).
- **Prebuild cleanliness & asset optimization:** Compress bundled images, subset fonts loaded via `expo-font`, and prefer `expo-image` for remote caching and decoding off the JS thread.
- **Router screen discipline:** Keep root `_layout.tsx` lightweight; hold native splash screen only until critical auth/font bootstrap resolves, then hide immediately to avoid stalled startup impressions.
- **Shared list & animation rules:** Enforce `FlashList`/`FlatList`, Reanimated UI-thread animations, and reduced-motion rules defined in [react-native.md](./react-native.md).
- **Bundle inspection:** Audit JS bundle size and tree-shaking prior to major releases; avoid importing unused Expo/icon packs wholesale.
- **Edge-to-edge readiness:** Enable Android edge-to-edge (`edgeToEdgeEnabled: true`) and test insets across gesture and 3-button navigation bars.

Cross-references: [advanced/performance.md](../../.ai/react-native/advanced/performance.md)

---

## 6. Testing Rules

- Validate Expo config generation and doctor checks (`expo-doctor`, config introspection, clean prebuild in CI) on every dependency or plugin change.
- Run Jest + RNTL unit tests for `src/` logic and route param validation; run Maestro E2E flows against EAS `preview` / dev builds (never Expo Go as final verification).
- Verify OTA update rollback and runtime-version mismatch protection in staging before shipping production updates.
- Verify Android adaptive icon, splash screen, edge-to-edge insets, iOS Universal Links, Android App Links, and permission dialogs on physical devices across both platforms.

Cross-references: [advanced/testing.md](../../.ai/react-native/advanced/testing.md) · [testing-standards.md](../../.ai/standards/testing-standards.md)

---

## 7. Code Review Checklist

- [ ] No hand-edited `ios/` or `android/` files committed; all native config lives in `app.config.ts` / `plugins/`.
- [ ] `app/` files contain navigation wiring only; feature logic stays in `src/features/`.
- [ ] `EXPO_PUBLIC_*` contains zero secrets; tokens use `expo-secure-store`.
- [ ] `runtimeVersion` uses `fingerprint` (or approved strict hash); OTA changes contain zero native edits.
- [ ] `android.allowBackup` disabled, cleartext blocked, and iOS `privacyManifests` updated when new APIs are added.
- [ ] Variant isolation (`development`, `staging`, `production`) preserves distinct bundle IDs, schemes, and Universal Link hosts.
- [ ] Universal/App Links validate params and auth state before navigating or mutating.
- [ ] `expo-doctor` and typecheck pass cleanly with zero new incompatible native packages.

---

## 8. Common Mistakes

| Mistake | Impact | Required Prevention |
|---|---|---|
| Testing production features only in Expo Go | Native modules, permissions, and Hermes bugs escape to prod | Require `expo-dev-client` and EAS `preview` builds |
| Committing hand-edited `ios/` / `android/` alongside CNG | `prebuild --clean` wipes fixes; upgrades become painful | Express every native change as an Expo Config Plugin |
| Using static `runtimeVersion` across native upgrades | Incompatible OTA JS update crashes installed store apps | Use `fingerprint` policy and block native changes in OTA |
| Putting API keys in `EXPO_PUBLIC_*` or `eas.json` | Keys trivially extracted from repo or app binary | Store secrets strictly server-side / in EAS Secrets |
| Putting business logic directly in `app/` routes | Tight router coupling, untestable screens, duplication | Keep `app/` thin; move screens to `src/features/*/screens/` |
| Shipping native plugin update via EAS Update | Immediate startup crash for existing binaries | Always cut a new EAS Build + store submission |
| Forgetting iOS `privacyManifests` for accessed APIs | App Store Connect rejection on submission | Declare required reasons in `app.config.ts` |

---

## 9. AI Instructions

1. `MUST` read `app.config.ts`, `eas.json`, `package.json`, `../../.ai/react-native/expo.md`, and [react-native.md](./react-native.md) before modifying Expo apps.
2. `MUST` implement native configuration changes declaratively via `app.config.ts` and Expo Config Plugins — never instruct direct edits to `ios/` or `android/` in CNG repos.
3. `MUST NOT` generate `AsyncStorage` token storage, private secrets inside `EXPO_PUBLIC_*`, hardcoded single-env `app.json` bundle IDs, or fat `app/` route files.
4. `MUST` check whether a requested change modifies native dependencies/config (requiring a new binary build) vs JS-only (OTA eligible) and flag it explicitly.
5. `MUST` verify all Expo Router dynamic routes validate params via schema and respect auth gating.
6. `MUST` report exact results of typecheck, lint, unit tests, and `expo-doctor`, plus any unverified device/EAS build checks.

---

## 10. Production Checklist

- [ ] `eas.json` profiles (`development`, `preview`, `production`) configured with isolated channels and environment variables.
- [ ] `runtimeVersion: { policy: 'fingerprint' }` verified; OTA update rollback drill tested in staging.
- [ ] `expo-doctor` passes with zero SDK mismatches or deprecated/unmaintained native dependencies.
- [ ] iOS `privacyManifests`, encryption flag, Associated Domains, and Android `allowBackup: false`, `autoVerify: true`, edge-to-edge, and network security plugin verified.
- [ ] EAS Build generates signed release IPA/AAB; Sentry source maps uploaded automatically on build.
- [ ] Tested on physical iOS and Android devices via TestFlight / Play Internal Testing before staged rollout.
- [ ] Store compliance artifacts ready per [app-store.md](../../.ai/react-native/advanced/app-store.md) and [play-store.md](../../.ai/react-native/advanced/play-store.md).
