# React Native: Expo vs Bare CLI Decision Matrix & Upgrade Playbooks

> **Purpose:** Architectural decision framework comparing Expo (CNG/EAS) vs Bare React Native CLI, migration playbooks in both directions, and disciplined React Native major-version upgrade procedures (including New Architecture adoption).  
> **Companions:** [expo.md](./expo.md) (Expo SDK 52+/EAS operational guide), [cli.md](./cli.md) (Bare CLI setup, Gradle/Xcode/Fastlane workflows), [native-modules.md](./native-modules.md).

---

## 1. Expo (CNG + Dev Client) vs Bare CLI Decision Matrix

Expo is **not** a "beginner sandbox" — with Prebuild (CNG), custom Config Plugins, Expo Modules API, and local/cloud EAS builds, Expo covers >90% of production enterprise apps. Evaluate concretely:

| Criterion | Expo (SDK 52+ / CNG / Dev Client) | Bare RN CLI (`@react-native-community/cli`) |
|---|---|---|
| Native upgrade velocity | **High** — single SDK bump + `prebuild --clean` | **Medium/Low** — manual `upgrade-helper` diffs in Gradle/Xcode/Podfile |
| Custom Swift/Kotlin/C++ modules | **Full** via Expo Modules API or TurboModules + Config Plugin | **Full** — direct Xcode/Android Studio editing |
| Brownfield embedding into existing native iOS/Android app | Awkward / limited | **Preferred** |
| Heavy custom Xcode targets (multiple extensions, WatchOS, CarPlay, custom C++ build graphs) | Possible with plugins, higher maintenance | **Often simpler** with hand-maintained `.xcodeproj` |
| Air-gapped / strict sovereign CI (no external build cloud) | Supported via `eas build --local` or Fastlane after `prebuild` | **Native fit** (zero Expo account dependency) |
| OTA JS updates | First-class (`eas update` w/ fingerprint safety) | Requires self-hosted solution (Stallion/custom) or `expo-updates` bare install |
| Recommended default for greenfield apps | **Default Yes** | Only when justified by ADR |

> **ADR Requirement:** Any greenfield project choosing Bare CLI over Expo CNG must record a brief ADR documenting the exact native requirement that Expo Config Plugins + Dev Client cannot cleanly satisfy.

---

## 2. Migration Playbooks

### A. Bare CLI → Expo (Recommended Modernization)
1. Install `expo` matching current RN minor version (`npx install-expo-modules@latest`).
2. Add `app.config.ts` capturing bundle ID, scheme, permissions, icons, splash, and entitlements.
3. Convert manual `Info.plist` / `AndroidManifest.xml` / `Podfile` / `build.gradle` edits one-by-one into built-in plugin configs or idempotent custom Config Plugins (`plugins/`).
4. Validate parity by running `npx expo prebuild --clean` on a branch and diffing generated `ios/` and `android/` against legacy folders.
5. Verify signing, push notifications, deep links, crash reporting, and native modules on **physical devices** (iOS + Android).
6. Once parity holds for one release cycle, add `ios/` and `android/` to `.gitignore`.

### B. Expo (CNG) → Bare CLI (Eject / Permanent Native Ownership)
1. Pin exact Expo SDK & RN version; run `npx expo prebuild --clean`.
2. Remove `ios/` and `android/` from `.gitignore` and commit them cleanly.
3. Replace `eas build` scripts with Fastlane/Gradle/Xcode lanes (see [cli.md](./cli.md)).
4. Keep or intentionally remove `expo-*` packages (most work standalone in Bare CLI once `expo` core package remains installed).

---

## 3. Major React Native Upgrade Playbook (Zero-Chaos)

Never upgrade RN, React, Navigation, Reanimated, and 20 third-party packages simultaneously.

1. **Audit readiness (1–2 days before):**
   - Check [React Native Upgrade Helper](https://react-native-community.github.io/upgrade-helper/) exact diff between `current` and `target` version.
   - Verify every native dependency against **New Architecture compatibility** (Fabric/TurboModules) and target SDK's Gradle/AGP/Xcode requirements.
   - Check Apple's minimum Xcode/iOS SDK deadline and Google Play's `targetSdkVersion` requirement.
2. **Branch & isolate:** Create `chore/rn-upgrade-0.XX` from `main`; upgrade **only** RN core + required toolchain bumps first.
3. **Apply native diffs surgically:**
   - Bare CLI: Apply `build.gradle`, `gradle.properties`, `gradle-wrapper.properties`, `Podfile`, `AppDelegate`, `MainApplication`, and `metro.config.js` diffs line-by-line. Never blindly overwrite customized signing/flavor blocks.
   - Expo: Run `npx expo install expo@^52.0.0 --fix` and `npx expo-doctor`.
4. **Update coupled native packages in lockstep:** `react-native-reanimated`, `react-native-gesture-handler`, `react-native-screens`, `react-native-safe-area-context`, `react-native-svg`, `@shopify/flash-list`.
5. **Clean native caches completely:**
   - `rm -rf node_modules ios/Pods ios/build android/build android/app/build`
   - Reinstall JS deps → `bundle exec pod install` → Gradle clean build.
6. **Verify matrix:**
   - Cold launch release build on **low-end Android** + **latest iOS**.
   - Exercise push notifications, biometric unlock, camera/file picker, deep links, WebView, maps, background sync, and Sentry symbolication.
   - Run full Detox/Maestro regression suite (see [advanced/testing.md](./advanced/testing.md)).
   - Roll out via staged Play Store rollout (5% → 25% → 100%) and iOS Phased Release (7 days).

---

## 4. New Architecture Migration Gotchas

- **Legacy Paper-only libraries:** Interop layer covers many simple ViewManagers, but complex libraries using `UIManager.dispatchViewManagerCommand`, `findNodeHandle`, or old bridge events often crash under Bridgeless mode. Replace unmaintained libs before flipping `newArchEnabled=true`.
- **Reanimated & Worklets:** Ensure exact major version compatibility with Hermes and RN version; clear Metro cache (`--reset-cache`) on every upgrade to avoid worklet serialization mismatches.
- **Synchronous layout assumptions:** `onLayout` and Fabric measurement run under C++ ShadowTree; verify `measureInWindow` callers handle async callbacks safely.
