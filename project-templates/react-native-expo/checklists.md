# React Native (Expo) Production Checklists

> **Template ID:** `react-native-expo`  
> **Companion Checklists:** [react-native-release.md](../../checklists/react-native-release.md) · [security-audit.md](../../checklists/security-audit.md) · [pre-pr.md](../../checklists/pre-pr.md) · [pre-release.md](../../checklists/pre-release.md)

---

## 1. Dependency Checklist

- [ ] Every native dependency verified compatible with the pinned Expo SDK and New Architecture (Fabric + TurboModules + Bridgeless).
- [ ] `npx expo-doctor` passes with zero version mismatches, peer conflicts, or unmaintained/deprecated native packages.
- [ ] Package manager lockfile committed and installed deterministically with frozen lockfile in CI (`pnpm install --frozen-lockfile` or equivalent).
- [ ] Transitive dependency audit (`dependency-audit.yml`) shows zero unresolved critical/high vulnerabilities.
- [ ] Third-party Expo Config Plugins audited for idempotency, permissions added, and iOS Privacy Manifest impact.
- [ ] No heavyweight unnecessary JS packages (e.g., full `lodash`/`moment`/un-tree-shaken icon packs) inflating Hermes bundle size.
- [ ] Node.js LTS pinned in `.nvmrc` and `packageManager` pinned in `package.json`.

## 2. Security Checklist

- [ ] Access/refresh tokens stored strictly in `expo-secure-store` (Keychain/Keystore) with restrictive accessibility — zero `AsyncStorage` token storage.
- [ ] All `EXPO_PUBLIC_*` variables audited to confirm **zero** private API keys, admin tokens, webhook secrets, or signing credentials.
- [ ] Signing credentials, APNs `.p8` key, Google Play service account JSON, and Sentry auth token stored solely in EAS Secrets / CI encrypted secrets.
- [ ] `android.allowBackup` set to `false` (unless encrypted backup policy is approved and documented).
- [ ] Android release cleartext HTTP traffic blocked via Config Plugin (`withAndroidSecurityNetworkConfig`); iOS ATS strictly enabled.
- [ ] iOS `privacyManifests` (`NSPrivacyTracking`, `NSPrivacyAccessedAPITypes`) and `usesNonExemptEncryption` accurately declared in `app.config.ts`.
- [ ] Verified HTTPS Universal Links (`associatedDomains`) and App Links (`autoVerify: true`) used instead of hijackable custom schemes for auth/sensitive flows.
- [ ] Dynamic Expo Router params validated via Zod before fetching or navigating; private routes enforce auth gating.
- [ ] Sentry/OTel telemetry configured with PII scrubbing (tokens, emails, phone numbers, auth headers redacted).
- [ ] EAS Update publish permissions restricted to protected CI workflows; OTA code-signing enabled if compliance requires.
- [ ] Runtime permissions (camera, location, notifications, biometrics) requested just-in-time with clear rationale and graceful permanent-denial fallback.
- [ ] Dependency supply-chain review and secret scan (`.gitleaks.toml`) green per [security.md](../../.ai/react-native/security.md).

## 3. Performance Checklist

- [ ] `newArchEnabled: true` and Hermes bytecode compilation active on both iOS and Android.
- [ ] Lists exceeding 20 items virtualized using `@shopify/flash-list` (or tuned `FlatList`) with stable `keyExtractor` and memoized row components.
- [ ] Remote images rendered with `expo-image` for caching and off-JS-thread decoding; bundled assets compressed and appropriately sized.
- [ ] Custom fonts subsetted and loaded via `expo-font`; splash screen held only until critical font/auth bootstrap resolves.
- [ ] Animations and gestures execute on the UI thread (`react-native-reanimated` worklets + `react-native-gesture-handler`) and honor `useReducedMotion()`.
- [ ] Android `edgeToEdgeEnabled: true` enabled and insets verified under gesture and 3-button navigation bars.
- [ ] `updates.fallbackToCacheTimeout` set to `0` so OTA checks never block cold start.
- [ ] JS bundle size inspected prior to major releases; unused dependencies/assets removed.
- [ ] Cold start time, memory growth, and scroll FPS profiled on physical mid/low-tier Android hardware and iOS device.

## 4. Testing Checklist

- [ ] TypeScript strict typecheck (`tsc --noEmit`), ESLint, and formatting checks pass with zero errors.
- [ ] Jest + React Native Testing Library unit/component tests cover `src/features/`, Zod schemas, auth refresh mutex, offline queue, and route param validation.
- [ ] Custom Expo Config Plugins verified by fixture tests and clean `npx expo prebuild --clean` run in CI.
- [ ] Maestro E2E flows cover critical journeys (auth, primary workflow, deep link, offline banner/retry, error recovery) against EAS `preview`/dev builds — not Expo Go.
- [ ] All four UI states (loading, empty, error, success) verified on primary screens.
- [ ] Accessibility verified on iOS VoiceOver and Android TalkBack, dynamic font scaling, keyboard avoidance, and WCAG 2.2 AA `>= 4.5:1` contrast.
- [ ] Dark mode, orientation lock/tablet support, safe areas, notches, and Android hardware back button verified on physical devices.
- [ ] OTA staging update and `eas update:rollback` drill tested; fingerprint mismatch protection confirmed.

## 5. Deployment Checklist

- [ ] `eas.json` profiles (`development`, `staging`, `production`) configured with isolated channels, `APP_VARIANT`, and remote `appVersionSource`.
- [ ] Variant isolation verified side-by-side (`com.example.app.dev`, `.staging`, production base) with matching deep-link domains and push configs.
- [ ] `runtimeVersion: { policy: 'fingerprint' }` confirmed active in `npx expo config --type public`.
- [ ] Changes classified explicitly as **JS-only (OTA eligible)** vs **native/config/plugin (new store binary required)**.
- [ ] Signed release IPA (iOS) and AAB (Android) built cleanly via EAS Build; JS/Hermes source maps and dSYMs uploaded automatically to Sentry.
- [ ] App Store Connect privacy nutrition labels, screenshots, review notes, and Play Console Data Safety form updated per [app-store.md](../../.ai/react-native/advanced/app-store.md) and [play-store.md](../../.ai/react-native/advanced/play-store.md).
- [ ] Internal testing track (TestFlight + Play Internal Testing) smoke-tested before promoting.
- [ ] Staged rollout percentage configured for store release (and `--rollout-percentage` for OTA updates) with crash-free session alert thresholds.
- [ ] Rollback procedure (`eas update:rollback` for OTA, store halt + hotfix tag for binary) confirmed with on-call owner.

## 6. Documentation Checklist

- [ ] Target repo `README.md` updated with setup commands, EAS profile table, device-testing instructions, and troubleshooting notes.
- [ ] `.env.example` synchronized with every `EXPO_PUBLIC_*` variable and required EAS Secret name (placeholder values only).
- [ ] Custom Config Plugins and local Expo Modules documented with rationale, native side effects, and upgrade impact.
- [ ] `.ai/memory/project-standards.md` populated with project identity, external skill registry refs, and active ADRs.
- [ ] Deep-link route table (Universal Links / App Links / push payload routes) documented and kept in sync with `app/`.
- [ ] Changelog / release notes and store-facing "What's New" copy drafted for the tagged version.
- [ ] Runbook updated for EAS Build failure triage, OTA rollback, certificate/APNs rotation, and Sentry alert escalation.

## 7. Definition of Done Checklist

- [ ] All acceptance criteria met with minimal, surgical diffs and zero dead code, stub handlers, or `any` escapes.
- [ ] No hand-edited `ios/` or `android/` artifacts committed; CNG rebuild remains deterministic.
- [ ] CI checks green (`typecheck`, `lint`, `test`, `expo-doctor`, `security-scan`, `dependency-audit`, clean prebuild).
- [ ] Peer code review completed against [expo.md](../../stack-standards/mobile/expo.md) Section 7 checklist.
- [ ] Native vs OTA release impact explicitly flagged in PR and release tracker.
- [ ] Physical-device smoke test executed on both iOS and Android for user-facing or native changes.
- [ ] Monitoring/telemetry confirms healthy crash-free sessions, latency, and zero unexpected error spikes after rollout.
