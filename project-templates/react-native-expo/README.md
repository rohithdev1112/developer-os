# React Native (Expo) Project Starter Pack

> **Template ID:** `react-native-expo`  
> **Category:** Mobile (Managed / Continuous Native Generation)  
> **Authority:** Built on [AGENTS.md](../../AGENTS.md), [Engineering Standards Index](../../.ai/standards/README.md), [React Native Stack Standard](../../stack-standards/mobile/react-native.md), and [Expo Stack Standard](../../stack-standards/mobile/expo.md).

---

## 1. Overview

This starter pack provides the zero-source-code blueprint, operational checklists, environment contract, and machine-readable manifest for shipping production **Expo SDK 52+** mobile applications using **Continuous Native Generation (CNG)**, **Expo Router**, **Development Builds (`expo-dev-client`)**, dynamic `app.config.ts`, custom **Expo Config Plugins**, **Expo Modules**, and **EAS Build / Submit / Update**.

Use this template when your app fits Expo's plugin and CNG lifecycle. If you require committed `ios/` and `android/` folders with heavy custom native Gradle/Podfile edits or Fastlane Match control, use [react-native-cli](../react-native-cli/README.md) instead.

---

## 2. Target Stack

| Layer | Standard Choice | Canonical Reference |
|---|---|---|
| Runtime & Framework | React Native + Expo SDK 52+ (New Architecture + Hermes) | [expo.md](../../.ai/react-native/expo.md) |
| Native Lifecycle | CNG (`npx expo prebuild`), `app.config.ts`, Config Plugins, Expo Modules | [expo.md](../../stack-standards/mobile/expo.md) |
| Navigation & Deep Links | Expo Router (`app/` thin routes), Universal Links / App Links | [navigation.md](../../.ai/react-native/navigation.md), [deep-links.md](../../.ai/react-native/advanced/deep-links.md) |
| Language & Validation | TypeScript (`strict: true`), Zod | [typescript.md](../../stack-standards/frontend/typescript.md), [zod.md](../../stack-standards/frontend/zod.md) |
| State & Data Fetching | TanStack Query + NetInfo offline manager, Zustand (minimal UI/session state) | [react-query.md](../../stack-standards/frontend/react-query.md), [zustand.md](../../stack-standards/frontend/zustand.md) |
| Forms | React Hook Form + Zod resolver | [react-hook-form.md](../../stack-standards/frontend/react-hook-form.md) |
| Secure Storage | `expo-secure-store` (iOS Keychain / Android Keystore) | [security.md](../../.ai/react-native/security.md) |
| Build, OTA & Release | EAS Build, EAS Submit, EAS Update (`runtimeVersion: fingerprint`) | [release.md](../../.ai/react-native/advanced/release.md) |
| Telemetry & Errors | Sentry / OpenTelemetry with PII scrubbing & source map upload | [logging-standards.md](../../.ai/standards/logging-standards.md) |
| Testing | Jest + React Native Testing Library + Maestro E2E | [testing.md](../../.ai/react-native/advanced/testing.md) |

---

## 3. Quickstart Workflow

```text
1. Copy this pack's README.md and .env.example to the target repo root,
   and blueprint.md, checklists.md, template.manifest.json to docs/project-template/.
2. Pin Node.js 22 LTS and package manager in .nvmrc and package.json#packageManager.
3. Configure dynamic app.config.ts and eas.json for development, staging, and production variants.
4. Copy .env.example to .env.local and fill non-secret EXPO_PUBLIC_* values only.
5. Run doctor and config introspection: npx expo-doctor && npx expo config --type public.
6. Build a custom development client via EAS: eas build --profile development --platform all.
7. Run quality gates before opening a PR: typecheck, lint, unit tests, expo-doctor.
8. Verify store-like builds with EAS preview profile and Maestro E2E flows on physical devices.
```

---

## 4. Environment & Secrets Note

Copy [.env.example](./.env.example) to `.env.local` for local development. **Never commit `.env` or `.env.local`.**

- Every `EXPO_PUBLIC_*` variable is **inlined into the shipped JS bundle in plaintext** and is readable from the APK/IPA. Store only public URLs, DSNs, client identifiers, and publishable keys there.
- APNs `.p8` keys, Google Play service account JSON, signing credentials, and Sentry auth tokens belong exclusively in **EAS Secrets** or encrypted CI environment variables per [secrets.md](../../.ai/security/secrets.md).

---

## 5. Pack Contents & Cross-References

| Artifact | Purpose |
|---|---|
| [blueprint.md](./blueprint.md) | Folder tree, architecture, naming, git/branch strategy, initialization steps, AI context skeleton |
| [checklists.md](./checklists.md) | Dependency, security, performance, testing, deployment, documentation, and DoD gates |
| [template.manifest.json](./template.manifest.json) | Machine-readable pack metadata, refs, skills tags, CI workflows, and checklist bindings |
| [.env.example](./.env.example) | Placeholder-only public runtime and EAS CI secret variable inventory |

### Authoritative Standards Links

- **Universal Agent Contract:** [AGENTS.md](../../AGENTS.md)
- **Engineering Standards Index:** [.ai/standards/README.md](../../.ai/standards/README.md)
- **Stack Standards:** [react-native.md](../../stack-standards/mobile/react-native.md) · [expo.md](../../stack-standards/mobile/expo.md) · [typescript.md](../../stack-standards/frontend/typescript.md)
- **Security & Auth:** [mobile security.md](../../.ai/react-native/security.md) · [auth.md](../../.ai/react-native/auth.md) · [owasp-top10.md](../../.ai/security/owasp-top10.md) · [supply-chain.md](../../.ai/security/supply-chain.md)
- **Testing & Performance:** [testing.md](../../.ai/react-native/advanced/testing.md) · [performance.md](../../.ai/react-native/advanced/performance.md) · [testing-standards.md](../../.ai/standards/testing-standards.md)
- **Deployment & Store Compliance:** [release.md](../../.ai/react-native/advanced/release.md) · [app-store.md](../../.ai/react-native/advanced/app-store.md) · [play-store.md](../../.ai/react-native/advanced/play-store.md) · [react-native-release.md](../../checklists/react-native-release.md)
- **CI Workflow Reference:** [ci-react-native.yml](../../.github/workflows/ci-react-native.yml) · [security-scan.yml](../../.github/workflows/security-scan.yml)
- **AI Skills Registry:** [registry.json](../../.ai/skills/registry.json) · [routing-matrix.md](../../.ai/skills/routing-matrix.md)
