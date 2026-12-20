# React Native CLI (Bare Workflow) Project Starter Pack

> **Template ID:** `react-native-cli`  
> **Category:** Mobile (Bare Native Workflow — Committed `ios/` & `android/`)  
> **Authority:** Built on [AGENTS.md](../../AGENTS.md), [Engineering Standards Index](../../.ai/standards/README.md), [React Native Stack Standard](../../stack-standards/mobile/react-native.md), and [React Native CLI Stack Standard](../../stack-standards/mobile/react-native-cli.md).

---

## 1. Overview

This starter pack provides the zero-source-code blueprint, operational checklists, environment contract, and machine-readable manifest for production **bare React Native CLI (`@react-native-community/cli`)** applications with committed `ios/` (Swift/Obj-C++, CocoaPods, Xcode schemes/xcconfigs) and `android/` (Kotlin/Gradle, `productFlavors`, R8/ProGuard) native projects, custom **TurboModules / JSI** wrappers, **Fastlane** CI signing and delivery, and strict multi-runtime toolchain pinning.

Default to [react-native-expo](../react-native-expo/README.md) unless custom native SDKs (BLE, NFC, custom crypto/video/payment bridges, MDM, or bespoke native build pipelines) justify owning `ios/` and `android/` directly per [react-native-cli.md](../../.ai/react-native/react-native-cli.md).

---

## 2. Target Stack

| Layer | Standard Choice | Canonical Reference |
|---|---|---|
| Runtime & CLI | React Native (`@react-native-community/cli`), New Architecture (Fabric + TurboModules + Bridgeless) + Hermes | [cli.md](../../.ai/react-native/cli.md) |
| Native Android | Kotlin, Gradle (AGP 8.x, JDK 17), `dev`/`staging`/`prod` `productFlavors`, R8 + `shrinkResources` | [react-native-cli.md](../../stack-standards/mobile/react-native-cli.md) |
| Native iOS | Swift/Obj-C++, CocoaPods (`bundle exec pod install`, locked `Podfile.lock`), Xcode schemes & xcconfigs | [cli.md](../../.ai/react-native/cli.md) |
| Native Boundaries | Typed TurboModule / native SDK adapter interfaces under `src/core/native/` | [native-modules.md](../../.ai/react-native/native-modules.md) |
| Navigation & Deep Links | React Navigation typed stack/tab navigators + validated Universal/App Links | [navigation.md](../../.ai/react-native/navigation.md), [deep-links.md](../../.ai/react-native/advanced/deep-links.md) |
| Language & Validation | TypeScript (`strict: true`), Zod | [typescript.md](../../stack-standards/frontend/typescript.md), [zod.md](../../stack-standards/frontend/zod.md) |
| Config & State | `react-native-config` (public only), TanStack Query, Zustand | [react-query.md](../../stack-standards/frontend/react-query.md), [zustand.md](../../stack-standards/frontend/zustand.md) |
| Secure Storage & Cache | `react-native-keychain` (hardware-backed), encrypted MMKV (non-secret caches only) | [security.md](../../.ai/react-native/security.md) |
| Signing & CI Delivery | Fastlane (`match`, `gym`, `pilot`, `supply`), Play App Signing, App Store Connect API `.p8` | [release.md](../../.ai/react-native/advanced/release.md) |
| Testing | Jest + React Native Testing Library + Detox / Maestro against R8/Release builds | [testing.md](../../.ai/react-native/advanced/testing.md) |

---

## 3. Quickstart Workflow

```text
1. Copy this pack's README.md and .env.example to the target repo root,
   and blueprint.md, checklists.md, template.manifest.json to docs/project-template/.
2. Install pinned toolchains matching .nvmrc (Node 22 LTS), .ruby-version (Ruby 3.3.x),
   .java-version (JDK 17), and .xcode-version (Xcode 16+).
3. Configure .npmrc with hoisted linker settings if using pnpm for autolinking compatibility.
4. Install JS deps and Ruby gems: pnpm install --frozen-lockfile && bundle install.
5. Install iOS pods deterministically: bundle exec pod install --project-directory=ios.
6. Copy .env.example to .env.dev (never commit) and verify autolinking: npx react-native config.
7. Run JS checks: typecheck, lint, unit tests, and react-native bundle dry-run.
8. Build flavored binaries: Android gradlew assembleDevDebug / iOS Xcode scheme AppDev.
```

---

## 4. Environment & Secrets Note

Copy [.env.example](./.env.example) to `.env.dev`, `.env.staging`, or `.env.prod` locally (all gitignored). **Never commit real `.env.*` files, keystores, or certificates.**

- Values compiled by `react-native-config` into the APK/IPA are **extractable metadata** — never place private API secrets, signing passwords, or admin credentials there.
- Android `.jks`/`.keystore` files, keystore passwords, iOS `.p12`/`.mobileprovision` files (via encrypted **Fastlane Match** repo), and App Store Connect `.p8` keys belong exclusively in encrypted CI secret storage per [secrets.md](../../.ai/security/secrets.md).

---

## 5. Pack Contents & Cross-References

| Artifact | Purpose |
|---|---|
| [blueprint.md](./blueprint.md) | Bare native folder tree, architecture, naming, git/branch strategy, initialization steps, AI context skeleton |
| [checklists.md](./checklists.md) | Toolchain, security, R8/native performance, release-build testing, Fastlane deployment, docs, and DoD gates |
| [template.manifest.json](./template.manifest.json) | Machine-readable pack metadata, refs, skills tags, CI workflows, and checklist bindings |
| [.env.example](./.env.example) | Placeholder-only `react-native-config` public values and Fastlane/Gradle/CI secret inventory |

### Authoritative Standards Links

- **Universal Agent Contract:** [AGENTS.md](../../AGENTS.md)
- **Engineering Standards Index:** [.ai/standards/README.md](../../.ai/standards/README.md)
- **Stack Standards:** [react-native.md](../../stack-standards/mobile/react-native.md) · [react-native-cli.md](../../stack-standards/mobile/react-native-cli.md) · [typescript.md](../../stack-standards/frontend/typescript.md)
- **Native Guides:** [cli.md](../../.ai/react-native/cli.md) · [native-modules.md](../../.ai/react-native/native-modules.md) · [project-structure.md](../../.ai/react-native/project-structure.md)
- **Security & Auth:** [mobile security.md](../../.ai/react-native/security.md) · [auth.md](../../.ai/react-native/auth.md) · [owasp-top10.md](../../.ai/security/owasp-top10.md) · [supply-chain.md](../../.ai/security/supply-chain.md)
- **Testing & Performance:** [testing.md](../../.ai/react-native/advanced/testing.md) · [performance.md](../../.ai/react-native/advanced/performance.md) · [testing-standards.md](../../.ai/standards/testing-standards.md)
- **Deployment & Store Compliance:** [release.md](../../.ai/react-native/advanced/release.md) · [app-store.md](../../.ai/react-native/advanced/app-store.md) · [play-store.md](../../.ai/react-native/advanced/play-store.md) · [react-native-release.md](../../checklists/react-native-release.md)
- **CI Workflow Reference:** [ci-react-native.yml](../../.github/workflows/ci-react-native.yml) · [security-scan.yml](../../.github/workflows/security-scan.yml)
- **AI Skills Registry:** [registry.json](../../.ai/skills/registry.json) · [routing-matrix.md](../../.ai/skills/routing-matrix.md)
