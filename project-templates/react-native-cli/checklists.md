# React Native CLI (Bare Workflow) Production Checklists

> **Template ID:** `react-native-cli`  
> **Companion Checklists:** [react-native-release.md](../../checklists/react-native-release.md) · [security-audit.md](../../checklists/security-audit.md) · [pre-pr.md](../../checklists/pre-pr.md) · [pre-release.md](../../checklists/pre-release.md)

---

## 1. Dependency Checklist

- [ ] All toolchain pins synchronized and committed: `.nvmrc`, `.ruby-version`, `.java-version`, `.xcode-version`, `packageManager`.
- [ ] All lockfiles clean and deterministic: JS lockfile, `Gemfile.lock`, `ios/Podfile.lock`, and Gradle wrapper.
- [ ] Native dependency autolinking verified cleanly via `npx react-native config` (including pnpm hoisted `.npmrc` settings if applicable).
- [ ] Every third-party native SDK audited for New Architecture (Fabric/TurboModules), AGP 8.x, and current Xcode SDK compatibility.
- [ ] Dependency security audit (`dependency-audit.yml`) shows zero unresolved critical/high vulnerabilities across JS and Ruby/native pods.
- [ ] Unused native pods/Gradle dependencies removed to keep binary size and compile times lean.
- [ ] React Native upgrades executed via React Native Upgrade Helper diffs without overwriting custom security configs or flavors.

## 2. Security Checklist

- [ ] Zero signing credentials committed: no `.jks`, `.keystore`, `.p12`, `.mobileprovision`, or keystore passwords in Git or CI logs.
- [ ] iOS signing managed via Fastlane Match (encrypted repo, `readonly: true` on CI); Android uses CI-injected upload keystore + **Play App Signing**.
- [ ] Auth tokens and sensitive keys stored strictly in `react-native-keychain` (`WHEN_UNLOCKED_THIS_DEVICE_ONLY`) — never `AsyncStorage` or unencrypted MMKV.
- [ ] `react-native-config` files audited to confirm zero private API keys, admin tokens, or webhook secrets compiled into binaries.
- [ ] Android release builds enforce `minifyEnabled true`, `shrinkResources true`, `allowBackup="false"`, and disabled cleartext HTTP traffic.
- [ ] iOS enforces ATS (`NSAllowsArbitraryLoads = false`) and accurate `PrivacyInfo.xcprivacy` required-reason API declarations.
- [ ] If TLS certificate pinning is active, at least one **backup/intermediate** public-key hash is pinned with automated expiry alerts.
- [ ] Root/jailbreak/debugger checks treated strictly as risk telemetry forwarded to the backend; server-side auth remains sole boundary.
- [ ] Debug menus, Flipper, mock auth flags, and verbose `console.log` statements stripped from release builds.
- [ ] Source maps (`.map`) never bundled inside the shipped `.aab`/`.ipa` — uploaded privately to Sentry/Crashlytics only.
- [ ] Secret scan (`.gitleaks.toml`) and OWASP mobile controls verified per [security.md](../../.ai/react-native/security.md).

## 3. Performance Checklist

- [ ] `newArchEnabled=true` and `hermesEnabled=true` enabled on Android with matching Pod flags on iOS.
- [ ] Metro configured with `inlineRequires: true` to optimize cold-start TTI.
- [ ] Gradle JVM heap/metaspace, parallel execution, build caching, and explicit `reactNativeArchitectures` configured cleanly.
- [ ] Android distributed via AAB (not fat APK) so users download only their device ABI slice.
- [ ] `proguard-rules.pro` uses minimal, surgical SDK keep rules (zero broad wildcard keeps disabling shrinking).
- [ ] High-frequency native bridges implemented via synchronous/zero-copy TurboModules/JSI rather than legacy batched JSON bridge calls.
- [ ] Lists virtualized (`FlashList`/`FlatList`), animations run via Reanimated UI-thread worklets respecting reduced motion, and images properly sized.
- [ ] Cold start time, Hermes memory allocations, native leaks, and scroll FPS profiled on physical mid/low-tier Android devices.

## 4. Testing Checklist

- [ ] TypeScript strict typecheck (`tsc --noEmit`), ESLint, and JS unit tests (Jest + RNTL) pass cleanly while mocking `src/core/native/`.
- [ ] `npx react-native config` autolinking check passes in CI.
- [ ] Android clean release build (`./gradlew testProdReleaseUnitTest bundleProdRelease`) passes with R8 enabled.
- [ ] iOS clean Release archive (`bundle exec pod install --deployment` + Fastlane `gym`) passes with matching deployment targets across pods.
- [ ] Detox or Maestro E2E smoke tests executed against **R8-minified Android release** and **iOS Release** builds (catching stripped reflection classes).
- [ ] Side-by-side flavor/scheme installation (`dev`, `staging`, `prod`) and deep-link routing verified on physical devices.
- [ ] Accessibility (VoiceOver/TalkBack, dynamic type, contrast, reduced motion), dark mode, keyboard, and offline recovery tested on both platforms.
- [ ] ProGuard `mapping.txt`, native `.so` symbols, and iOS dSYMs confirmed readable in Sentry/Crashlytics symbolication test.

## 5. Deployment Checklist

- [ ] Fastlane lanes (`ios beta`, `android internal`, release lanes) run reproducibly on clean CI runners without manual laptop builds.
- [ ] Production bundle IDs, Android application IDs, deep-link domains, Firebase/APNs configs, and store signing certs double-checked.
- [ ] Automatic upload of JS/Hermes source maps, Android `mapping.txt` + native `.so` symbols, and iOS dSYMs verified on release artifacts.
- [ ] App Store Connect privacy manifest / labels and Google Play Data Safety declarations verified per [app-store.md](../../.ai/react-native/advanced/app-store.md) and [play-store.md](../../.ai/react-native/advanced/play-store.md).
- [ ] Internal tracks (TestFlight / Play Internal Testing) smoke-tested on real devices before promoting to production.
- [ ] Staged store rollout enabled with crash-free session, ANR, and startup-time alerting thresholds configured.
- [ ] Rollback / expedited hotfix plan documented (halting staged rollout + patching from release tag).

## 6. Documentation Checklist

- [ ] Target repo `README.md` documents pinned toolchains, `.npmrc` hoisting, `bundle exec pod install`, flavor run commands, and troubleshooting.
- [ ] `.env.example` lists every `react-native-config` public variable and required CI/Fastlane secret name (placeholders only).
- [ ] Every native SDK / TurboModule in `src/core/native/` documented with platform permissions, ProGuard notes, and privacy manifest impact.
- [ ] `.ai/memory/project-standards.md` updated with Bare CLI rationale ADR, signing custody, and external skill registry references.
- [ ] Signing key rotation, Fastlane Match onboarding, and RN upgrade runbooks maintained and current.
- [ ] Store release notes / changelog drafted for the SemVer tag.

## 7. Definition of Done Checklist

- [ ] Acceptance criteria met with surgical diffs, strict typing, and zero direct native bridge imports outside `src/core/native/`.
- [ ] Zero signing keys, secrets, or dev-only flags leaked into source control or release binaries.
- [ ] All CI stages green: Linux JS checks, Android R8 release build, macOS iOS Release compile/archive, security scan, dependency audit.
- [ ] Peer code review completed against [react-native-cli.md](../../stack-standards/mobile/react-native-cli.md) Section 7 checklist.
- [ ] `Podfile.lock`, `Gemfile.lock`, and `proguard-rules.pro` kept synchronized when native dependencies change.
- [ ] Physical-device verification executed on both iOS and mid/low-tier Android release artifacts.
- [ ] Post-release crash-free session rate, ANR rate, and telemetry dashboards verified healthy.
