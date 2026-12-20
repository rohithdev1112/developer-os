# React Native CLI Stack Standard

> **Authority:** Inherits [base-contract.md](../../.ai/standards/base-contract.md), [Standards Index](../../.ai/standards/README.md), and [AGENTS.md](../../AGENTS.md), plus shared cross-platform rules in [react-native.md](./react-native.md).  
> **Scope:** Bare React Native CLI (`@react-native-community/cli`) repositories with committed `ios/` and `android/` native projects, custom native SDKs/TurboModules, Fastlane CI builds, and strict toolchain pinning.  
> **Canonical Refs:** [cli.md](../../.ai/react-native/cli.md) · [react-native-cli.md](../../.ai/react-native/react-native-cli.md) · [react-native-cli layout](../../.ai/standards/folder-structures/react-native-cli.md) · [native-modules.md](../../.ai/react-native/native-modules.md) · [project-structure.md](../../.ai/react-native/project-structure.md) · [release.md](../../.ai/react-native/advanced/release.md)

---

## 1. Folder Structure

```text
mobile-rn-cli/
├── android/                            # Committed Kotlin/Gradle (flavors: dev/staging/prod)
│   ├── app/
│   │   ├── build.gradle                # Flavors, signing hooks, R8/ProGuard config
│   │   ├── proguard-rules.pro          # Keep rules for Hermes, Reanimated, TurboModules
│   │   └── src/{dev,staging,prod}/     # Flavor-specific assets & platform configs
│   └── gradle.properties               # newArchEnabled, hermesEnabled, JVM/caching flags
├── ios/                                # Committed Swift/Obj-C++ (schemes: Dev/Staging/Prod)
│   ├── Podfile                         # Autolinking, Hermes/Fabric, min deployment target
│   ├── Podfile.lock                    # Committed deterministic CocoaPods lockfile
│   └── AppName/                        # Entitlements, PrivacyInfo.xcprivacy, Info.plist
├── fastlane/                           # Reproducible CI build, Match signing & store lanes
├── src/
│   ├── app/
│   │   ├── App.tsx                     # Root composition, ErrorBoundary, GestureHandler
│   │   ├── navigation/                 # Typed stack/tab navigators + validated linking
│   │   └── providers/                  # Theme, Query, Auth, SafeArea providers
│   ├── config/
│   │   └── env.ts                      # Schema-validated react-native-config (public ONLY)
│   ├── core/
│   │   ├── api/                        # HTTP client, refresh mutex, optional TLS pinning
│   │   ├── security/                   # react-native-keychain + risk telemetry signals
│   │   ├── storage/                    # Encrypted MMKV for non-secret caches
│   │   ├── native/                     # Typed TurboModule / native SDK adapter interfaces
│   │   └── theme/                      # Semantic design tokens
│   ├── components/ui/
│   └── features/
│       └── <feature>/
│           ├── api/
│           ├── components/
│           ├── hooks/
│           ├── screens/
│           ├── schemas/
│           └── index.ts
├── __tests__/                          # Jest + RNTL suites
├── e2e/                                # Detox or Maestro E2E suites
├── .nvmrc                              # Pinned Node.js LTS
├── .ruby-version                       # Pinned Ruby for Bundler/CocoaPods/Fastlane
├── .java-version                       # Pinned JDK matching AGP
├── Gemfile / Gemfile.lock              # Locked CocoaPods & Fastlane versions
└── metro.config.js                     # Metro bundler config
```

- All third-party native SDKs and custom TurboModules `MUST` be wrapped behind typed TypeScript interfaces in `src/core/native/` so features and unit tests stay hardware-independent.
- Use Bare CLI only when custom native requirements justify owning `ios/` and `android/` maintenance; default to [expo.md](./expo.md) otherwise per [react-native-cli.md](../../.ai/react-native/react-native-cli.md).

---

## 2. Naming Convention

| Artifact | Convention | Example Pattern |
|---|---|---|
| Android product flavors | Lowercase environment nouns | `dev`, `staging`, `prod` |
| Android application IDs | Suffix per non-prod flavor | `com.company.app.dev`, `com.company.app.staging` |
| iOS schemes & xcconfigs | `PascalCase` matching environment | `AppDev`, `AppStaging`, `AppProd` |
| Native wrapper modules | `<capability>.native.ts` inside `src/core/native/` | `biometrics.native.ts`, `nfc-reader.native.ts` |
| TurboModule specs | `Native<Module>.ts` (Codegen contract) | `NativeSecureEnclave.ts` |
| ProGuard rules | Grouped comments per SDK in `proguard-rules.pro` | R8 keep rules for TurboModules |
| JS feature & UI files | Same as [react-native.md](./react-native.md) | `payments.screen.tsx` |

- Tool version pin files (`.nvmrc`, `.ruby-version`, `.java-version`, `.xcode-version`, `Gemfile.lock`, `Podfile.lock`, JS lockfile) `MUST` stay committed and synchronized across dev machines and CI.

---

## 3. Architecture

- **Deterministic toolchain pinning:** Pin Node.js 22 LTS, package manager (with hoisted linker settings in `.npmrc` if using pnpm so Gradle/CocoaPods autolinking resolves cleanly), Ruby 3.3+ with Bundler, JDK 17 (matching AGP 8.x / RN 0.76+), CocoaPods via `bundle exec pod install`, and Xcode version matching App Store mandates.
- **New Architecture & Hermes:** Enable `newArchEnabled=true` and `hermesEnabled=true` on Android and matching Pod flags on iOS; enforce consistent minimum deployment targets across all CocoaPods targets in `post_install`.
- **Environment isolation:** Maintain strict `dev` / `staging` / `prod` Android `productFlavors` and iOS xcconfig/schemes with distinct bundle/application IDs, display names, deep-link hosts, and backend configs so all three install side-by-side.
- **Clean native boundary:** Features `MUST NOT` import raw native bridges directly; all platform-specific APIs, permissions, BLE/NFC/payment SDKs, and TurboModules sit behind typed adapters in `src/core/native/`.
- **Upgrade discipline:** Execute React Native minor/major upgrades sequentially using React Native Upgrade Helper diffs, auditing native diffs line-by-line rather than blindly overwriting `ios/`/`android/`.
- **Reproducible CI builds:** Drive archiving, signing, symbol upload, and store submission through version-controlled Fastlane lanes executed in clean CI runners.

Cross-references: [cli.md](../../.ai/react-native/cli.md) · [native-modules.md](../../.ai/react-native/native-modules.md) · [react-native.md](./react-native.md)

---

## 4. Security Rules

- **Zero committed signing credentials:** Android release keystores (`.jks`, `.keystore`), passwords, iOS certificates (`.p12`), and provisioning profiles (`.mobileprovision`) `MUST NEVER` be committed to git; inject via CI secret stores and Fastlane Match (encrypted repo).
- **Hardware-backed secrets:** Use `react-native-keychain` configured with device-only unlocked accessibility (`WHEN_UNLOCKED_THIS_DEVICE_ONLY`) for tokens and keys — never `AsyncStorage` or unencrypted MMKV.
- **Public config awareness:** `react-native-config` values compiled into binaries remain extractable; store zero private API secrets or admin credentials in mobile env files.
- **Release hardening:** Enable Android R8 shrinking/obfuscation (`minifyEnabled true`, `shrinkResources true`) and disable cleartext HTTP traffic; keep iOS ATS strictly enforced (`NSAllowsArbitraryLoads = false`).
- **TLS / certificate pinning:** If pinning certificates for fintech/enterprise apps, `MUST` pin at least one **backup/intermediate** public-key hash with automated rotation monitoring and expiry alerts so rotation never bricks installed apps.
- **Integrity/tamper signals:** Treat client-side jailbreak/root/debugger detection strictly as risk telemetry forwarded to the backend; server-side authorization remains the sole security boundary.
- **Debug stripping:** Strip Flipper, dev menus, mock auth flags, and verbose `console.log` statements from release builds.

Cross-references: [security.md](../../.ai/react-native/security.md) · [secrets.md](../../.ai/security/secrets.md) · [owasp-top10.md](../../.ai/security/owasp-top10.md)

---

## 5. Performance Rules

- **Gradle build hygiene:** Configure appropriate JVM heap/metaspace, parallel execution, build caching, and explicit ABI targets (`reactNativeArchitectures`) so release APKs/AABs remain compact and CI stays fast.
- **ABI splits / App Bundles:** Distribute Android via AAB (Play App Signing) so users download only their device ABI slice; avoid shipping unused debug architectures in release builds.
- **ProGuard / R8 verification:** Maintain minimal, surgical keep rules instead of broad `-keep class **` rules that destroy binary shrinking and startup gains.
- **TurboModules & JSI:** Prefer synchronous/zero-copy TurboModules/JSI for high-frequency native bridges rather than legacy batched JSON bridge calls.
- **Runtime profiling:** Profile cold-start time, Hermes memory allocations, native memory leaks, and scroll FPS on physical mid/low-tier Android hardware — not solely flagship iPhones or emulators.
- **Shared mobile rules:** Follow list virtualization, UI-thread animation, image resizing, and accessibility invariants in [react-native.md](./react-native.md).

Cross-references: [advanced/performance.md](../../.ai/react-native/advanced/performance.md)

---

## 6. Testing Rules

- Unit tests (Jest + RNTL) `MUST` mock `src/core/native/` adapter interfaces cleanly without relying on physical device hardware.
- Autolinking resolution (`react-native config`) and native clean builds for **both** iOS (Release scheme) and Android (`assembleProdRelease` / `bundleProdRelease`) `MUST` pass in CI before merging native dependency PRs.
- R8/ProGuard-minified release builds `MUST` be exercised via E2E smoke tests (Detox or Maestro) to catch stripped reflection classes, TurboModule lookups, or Hermes edge cases.
- Signing, symbol upload (ProGuard `mapping.txt`, native `.so` symbols, iOS dSYMs), and flavor isolation `MUST` be verified on staging builds prior to production release.

Cross-references: [advanced/testing.md](../../.ai/react-native/advanced/testing.md) · [testing-standards.md](../../.ai/standards/testing-standards.md)

---

## 7. Code Review Checklist

- [ ] Zero signing keys, keystores, `.p12`, `.mobileprovision`, or private secrets committed in `android/`, `ios/`, or env files.
- [ ] Toolchain pins (`.nvmrc`, `.ruby-version`, `.java-version`, `Gemfile.lock`, `Podfile.lock`) updated consistently when versions change.
- [ ] Native SDKs/TurboModules wrapped behind typed interfaces in `src/core/native/`.
- [ ] Android flavors (`dev`/`staging`/`prod`) and iOS schemes stay aligned with distinct IDs, deep links, and configs.
- [ ] R8/ProGuard keep rules are surgical and tested against an actual minified release build.
- [ ] `react-native-keychain` uses restrictive device-only accessibility; TLS/ATS enforced; backup pins included if pinning is active.
- [ ] `ios/Podfile.lock` updated deterministically via `bundle exec pod install` with matching deployment targets.
- [ ] Debug hooks, mock flags, and `console.log` statements gated out of release builds.

---

## 8. Common Mistakes

| Mistake | Impact | Required Prevention |
|---|---|---|
| Unpinned Node / Ruby / JDK / CocoaPods versions | "Works on my machine" breaks CI and teammate builds | Commit all version files and run via Bundler/pinned toolchains |
| Committing `.jks` / `.p12` signing files to git | Permanent key compromise requiring store app re-keying | Use CI secrets and Fastlane Match encrypted storage |
| Pinning leaf cert without backup key | Certificate rotation permanently bricks installed apps | Pin intermediate/backup keys with expiry alerts |
| Skipping minified release testing on Android | R8 strips SDK reflection classes; immediate prod crash | Gate merges/releases on signed R8 release smoke tests |
| Using pnpm strict layout without hoisted config | Gradle/CocoaPods autolinking fails to locate RN packages | Configure hoisted linker patterns and verify `react-native config` |
| Calling raw native modules across feature screens | Untestable UI code and painful SDK replacement | Isolate behind typed `src/core/native/` wrappers |
| Blindly overwriting `ios/`/`android/` during RN upgrade | Drops custom security configs, flavors, and signing hooks | Diff carefully via React Native Upgrade Helper |

---

## 9. AI Instructions

1. `MUST` inspect `package.json`, `android/gradle.properties`, `android/app/build.gradle`, `ios/Podfile`, `../../.ai/react-native/cli.md`, and [react-native.md](./react-native.md) before modifying Bare CLI apps.
2. `MUST` respect pinned toolchain versions (Node, Ruby, JDK, CocoaPods, AGP, Xcode) and pnpm hoisting constraints when recommending commands or dependency changes.
3. `MUST NOT` advise committing signing credentials, disabling ATS/cleartext checks in release, disabling R8/ProGuard globally, or adding leaf-only cert pins.
4. `MUST` wrap every new native SDK or TurboModule behind a typed interface in `src/core/native/` and note required ProGuard rules, iOS privacy manifest entries, and `Podfile.lock` regeneration.
5. `MUST` flag breaking native edits requiring clean rebuilds across both iOS and Android.
6. `MUST` run JS typecheck/lint/tests and explicitly call out any unexecuted native macOS/Xcode/Gradle release verification steps.

---

## 10. Production Checklist

- [ ] CI builds signed Android AAB (R8 + `shrinkResources` on) and iOS IPA via Fastlane using encrypted secrets / Match.
- [ ] ProGuard `mapping.txt`, Android native `.so` symbols, and iOS dSYMs uploaded automatically to Sentry/Crashlytics.
- [ ] Toolchain lockfiles (`packageManager`, `Gemfile.lock`, `Podfile.lock`, JS lockfile) clean and reproducible from fresh runner.
- [ ] Flavors/schemes verified side-by-side; production bundle ID, deep-link domains, and Firebase/APNs configs double-checked.
- [ ] `PrivacyInfo.xcprivacy`, Android Data Safety, ATS, cleartext ban, and backup certificate pins (if used) verified.
- [ ] Signed release build tested on physical low/mid-tier Android and iOS devices (cold start, scroll FPS, offline, permissions).
- [ ] Store submission readiness verified against [app-store.md](../../.ai/react-native/advanced/app-store.md) and [play-store.md](../../.ai/react-native/advanced/play-store.md).
