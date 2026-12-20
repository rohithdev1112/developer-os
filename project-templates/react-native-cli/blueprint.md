# React Native CLI (Bare Workflow) Project Blueprint

> **Template ID:** `react-native-cli`  
> **Canonical Sources:** [AGENTS.md](../../AGENTS.md) · [Standards Index](../../.ai/standards/README.md) · [React Native CLI Stack Standard](../../stack-standards/mobile/react-native-cli.md) · [Bare CLI Folder Layout](../../.ai/standards/folder-structures/react-native-cli.md) · [Bare CLI Setup Guide](../../.ai/react-native/cli.md)

---

## 1. Standard Folder Structure

```text
mobile-rn-cli/
├── android/                            # Committed Kotlin/Gradle native project
│   ├── app/
│   │   ├── build.gradle                # productFlavors (dev/staging/prod), signing env hooks, R8/shrinkResources
│   │   ├── proguard-rules.pro          # Surgical keep rules (Hermes, Reanimated, TurboModules, native SDKs)
│   │   └── src/
│   │       ├── dev/                    # Dev flavor resources, icons, network config, Firebase config
│   │       ├── staging/                # Staging flavor resources & configs
│   │       ├── prod/                   # Prod flavor resources & release configs
│   │       └── main/                   # Shared Kotlin/Java sources & AndroidManifest.xml
│   ├── gradle/wrapper/                 # Pinned Gradle wrapper
│   └── gradle.properties               # newArchEnabled, hermesEnabled, reactNativeArchitectures, JVM/cache flags
├── ios/                                # Committed Swift/Obj-C++ native project
│   ├── Podfile                         # Autolinking, Hermes/Fabric flags, unified deployment target post_install
│   ├── Podfile.lock                    # Deterministic locked CocoaPods dependency graph
│   ├── Config/                         # Dev.xcconfig, Staging.xcconfig, Prod.xcconfig (non-secret values)
│   ├── AppName.xcodeproj/              # Shared Xcode schemes (AppDev, AppStaging, AppProd)
│   └── AppName/                        # Entitlements, Info.plist, PrivacyInfo.xcprivacy, native sources
├── fastlane/                           # Reproducible CI signing, archiving & store upload lanes
│   ├── Fastfile                        # iOS (match, gym, pilot) & Android (gradle, supply) lanes
│   ├── Appfile                         # Bundle IDs / package names & non-secret team identifiers
│   └── Matchfile                       # Encrypted private certificate repository config (readonly on CI)
├── src/
│   ├── app/
│   │   ├── App.tsx                     # Root composition, ErrorBoundary, GestureHandlerRootView
│   │   ├── navigation/                 # Typed React Navigation stacks/tabs + validated deep linking
│   │   └── providers/                  # Theme, QueryClient, Auth, SafeArea providers
│   ├── config/
│   │   └── env.ts                      # Zod-validated react-native-config (public values ONLY)
│   ├── core/
│   │   ├── api/                        # HTTP client, token refresh mutex, optional backup-pinned TLS hook
│   │   ├── security/                   # react-native-keychain wrapper + root/jailbreak risk telemetry signal
│   │   ├── storage/                    # Encrypted MMKV for non-secret offline caches
│   │   ├── native/                     # Typed TurboModule / JSI / third-party native SDK adapter interfaces
│   │   ├── telemetry/                  # Sentry / Crashlytics wrapper with PII scrubbing
│   │   └── theme/                      # Semantic design tokens (light/dark, spacing, typography)
│   ├── components/
│   │   └── ui/                         # Shared safe-area UI primitives & loading/empty/error states
│   └── features/
│       └── <feature>/
│           ├── api/                    # TanStack Query definitions & request adapters
│           ├── components/             # Feature-scoped memoized components
│           ├── hooks/                  # Feature orchestration hooks
│           ├── screens/                # Feature screens
│           ├── schemas/                # Zod runtime contracts
│           └── index.ts                # Public feature barrel export
├── __tests__/                          # Jest + React Native Testing Library (mocking src/core/native/)
├── e2e/                                # Detox or Maestro suites run against minified release builds
├── .env.example                        # Placeholder-only react-native-config & CI signing secret inventory
├── .npmrc                              # Hoisted linker config (required when using pnpm with autolinking)
├── .nvmrc                              # Pinned Node.js 22 LTS
├── .ruby-version                       # Pinned Ruby 3.3.x (Bundler / CocoaPods / Fastlane)
├── .java-version                       # Pinned JDK 17 (matching AGP 8.x)
├── .xcode-version                      # Pinned Xcode matching App Store requirement
├── Gemfile / Gemfile.lock              # Locked CocoaPods & Fastlane versions
├── metro.config.js                     # inlineRequires + monorepo-safe resolver config
└── package.json                        # Scripts, deps, and pinned packageManager
```

- All native SDKs and custom TurboModules sit behind typed TypeScript interfaces in `src/core/native/` so feature code and unit tests stay decoupled from device hardware.

---

## 2. Architecture Document

### Layers & Responsibilities

| Layer | Directory | Allowed Dependencies | Forbidden Responsibilities |
|---|---|---|---|
| Native Hosts & Build | `android/`, `ios/`, `fastlane/` | Gradle/AGP, CocoaPods, Xcode, Fastlane | Committed signing keys, leaf-only cert pins, disabled ATS/R8 in release |
| Native Adapter Boundary | `src/core/native/` | TurboModule Codegen specs, native SDK packages | Business workflows, screen state, unguarded direct bridge calls |
| App Shell & Navigation | `src/app/` | `src/features/*`, `src/core/*`, `src/components/ui` | Feature business rules or raw native module imports |
| Feature Modules | `src/features/<feature>/` | `src/core/*`, `src/components/ui`, `src/config/env` | Importing sibling feature internals or raw native bridges |
| Core Infrastructure | `src/core/` | `src/config/env`, approved libraries | Feature copy, screen navigation state |
| Shared UI Kit | `src/components/ui/` | `src/core/theme` | API calls, native SDKs, auth token access |

### Trust Boundaries & Data Flow

1. **Deterministic Toolchain & Build Graph:** `.nvmrc`, `.ruby-version`, `.java-version`, `.xcode-version`, `Gemfile.lock`, `Podfile.lock`, and the JS lockfile eliminate dev-vs-CI drift. Android `productFlavors` (`dev`/`staging`/`prod`) and iOS schemes/xcconfigs (`AppDev`/`AppStaging`/`AppProd`) isolate bundle/application IDs, deep-link hosts, and platform configs side-by-side.
2. **Hardware-Backed Security & Config:** `react-native-config` supplies validated non-secret environment values. Auth tokens live strictly inside `react-native-keychain` (`WHEN_UNLOCKED_THIS_DEVICE_ONLY`). Non-secret caches may use encrypted MMKV. Root/jailbreak/debugger checks serve strictly as risk telemetry forwarded to the backend; server-side authorization stays authoritative.
3. **Network & Optional TLS Pinning:** HTTP client enforces HTTPS/ATS, refresh mutex locking, and timeouts. When enterprise/fintech apps enable TLS public-key pinning, at least one backup/intermediate pin is included with expiry alerts so certificate rotation never bricks installed clients.
4. **Native Module / TurboModule Bridge:** High-frequency or hardware integrations (BLE, NFC, biometrics, payment terminals) expose typed TurboModule/JSI specs (`Native<Module>.ts`) wrapped inside `src/core/native/<capability>.native.ts` with deterministic mock implementations for Jest.
5. **Fastlane CI Signing & Symbol Upload:** Clean runners decode Android upload keystore from CI secrets (Play App Signing enabled) or sync iOS certs via `fastlane match` (`readonly: true`), compile release AAB/IPA with R8 shrinking, upload ProGuard `mapping.txt`, native `.so` symbols, JS/Hermes source maps, and iOS dSYMs, and ship to internal testing tracks.

### Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Dev/CI native build drift causes constant failures | Commit all version pin files and lockfiles (`Gemfile.lock`, `Podfile.lock`); enforce `bundle exec` and pinned runner images. |
| R8/ProGuard strips reflection classes and crashes prod | Run Detox/Maestro E2E smoke tests against **minified release builds**, not just debug JS; maintain surgical keep rules. |
| Compromised signing credentials committed to Git | Never commit `.jks`, `.keystore`, `.p12`, or `.mobileprovision`; inject via CI secrets + encrypted Fastlane Match + Play App Signing. |
| Certificate pinning bricks app during cert rotation | Always pin intermediate/backup public-key hashes and monitor rotation dates proactively. |
| pnpm strict layout breaks Gradle/CocoaPods autolinking | Configure `.npmrc` hoisted patterns for `react-native` packages and assert `npx react-native config` in CI. |
| Major RN upgrade drops custom native security settings | Apply upgrades line-by-line via React Native Upgrade Helper diffs; never blindly overwrite `ios/` or `android/`. |

### Non-Negotiable Invariants

- Zero signing keys, keystores, `.p12`, `.mobileprovision`, or private secrets in Git or mobile env files.
- Zero raw native SDK/TurboModule imports outside `src/core/native/`.
- Zero tokens in `AsyncStorage` or unencrypted MMKV.
- ATS enabled (`NSAllowsArbitraryLoads = false`), Android cleartext HTTP blocked in release, R8 + `shrinkResources` active in release.
- Debug menus, Flipper, mock auth flags, and verbose `console.log` stripped from release artifacts.

---

## 3. Naming Conventions

| Artifact | Convention | Example Pattern |
|---|---|---|
| Android `productFlavors` | Lowercase environment nouns | `dev`, `staging`, `prod` |
| Android application IDs | Reverse DNS + non-prod suffix | `com.example.app.dev`, `com.example.app.staging` |
| iOS schemes & xcconfigs | `PascalCase` matching environment | `AppDev`, `AppStaging`, `AppProd` |
| Native adapter modules | `<capability>.native.ts` in `src/core/native/` | `biometrics.native.ts`, `nfc-reader.native.ts` |
| TurboModule Codegen specs | `Native<Module>.ts` | `NativeSecureEnclave.ts` |
| ProGuard keep rule blocks | Grouped comments by SDK in `proguard-rules.pro` | Hermes, Reanimated, TurboModules sections |
| Feature directories | Plural/domain `kebab-case` | `src/features/payments/` |
| Screen files | `<name>.screen.tsx` in `screens/` | `payments.screen.tsx` |
| Fastlane lanes | Lowercase `snake_case` under platform block | `ios beta`, `android internal` |
| Env vars (`react-native-config`) | `UPPER_SNAKE_CASE` (public only) | `API_BASE_URL`, `DEEP_LINK_HOST` |

Refer to [naming.md](../../.ai/standards/naming.md) for cross-stack naming rules.

---

## 4. Git Strategy

Follow [git.md](../../.ai/standards/git.md) and [commit-conventions.md](../../.ai/standards/commit-conventions.md):

- **Conventional Commits:** `feat:`, `fix:`, `perf:`, `refactor:`, `test:`, `docs:`, `build:`, `ci:`, `chore:` with native-aware scopes (e.g., `build(ios):`, `build(android):`, `feat(native):`, `ci(fastlane):`).
- **Separate native upgrades from features:** Isolate RN version upgrades, CocoaPods/Gradle bumps, and ProGuard rule edits in dedicated PRs so regressions remain trivially bisectable.
- **Strict `.gitignore`:** Block `.env.*` (except `.env.example`), `*.jks`, `*.keystore`, `*.p12`, `*.mobileprovision`, `ios/Pods/`, `ios/build/`, `android/.gradle/`, `android/app/build/`, and `*.map` outputs from source control.
- **Commit deterministic lockfiles:** Always commit `Podfile.lock`, `Gemfile.lock`, JS lockfile, and Gradle wrapper files together when dependencies change.

---

## 5. Branch Strategy

Follow [branching.md](../../.ai/standards/branching.md) and [branch-strategy.md](../../docs/branch-strategy.md):

- **`main`:** Always buildable and releasable on both iOS and Android; protected (PR required, JS + native CI checks green, code review, no force-push). Tag production releases with SemVer (`vMAJOR.MINOR.PATCH`).
- **Short-lived feature branches:** `feat/<ticket>-<slug>`, `fix/<ticket>-<slug>`, `native/<ticket>-<slug>`, `upgrade/rn-<major-minor>` branched from `main`.
- **Environment mapping via native flavors/schemes:**
  - Feature PRs -> Linux JS gate + Android release check + macOS iOS pod/compile verification when native files change.
  - `main` merge -> Fastlane `staging` lanes (`AppStaging` / `stagingRelease`) to TestFlight internal + Play Internal Testing.
  - Release tag `vX.Y.Z` -> Fastlane `prod` signed AAB/IPA + symbol upload + staged store rollout.
- **Hotfix branches:** `hotfix/<ticket>-<slug>` branched from release tag, cherry-picked back to `main` after expedited store submission.

---

## 6. Project Initialization Workflow

- [ ] **1. Copy template pack:** Place `README.md` and `.env.example` at repo root; place `blueprint.md`, `checklists.md`, and `template.manifest.json` under `docs/project-template/`.
- [ ] **2. Sync AI governance:** Run `scripts/sync-ai-config.ps1` (or `.sh`) and copy Section 7 into `.ai/memory/project-standards.md`.
- [ ] **3. Pin toolchains:** Commit `.nvmrc` (Node 22 LTS), `.ruby-version` (3.3.x), `.java-version` (JDK 17), `.xcode-version`, `Gemfile` / `Gemfile.lock`, and `package.json#packageManager`.
- [ ] **4. Configure package hoisting:** Add `.npmrc` hoisted patterns when using pnpm and verify `npx react-native config` resolves autolinked modules cleanly.
- [ ] **5. Configure Android flavors & hardening:** Set `newArchEnabled=true`, `hermesEnabled=true`, explicit `reactNativeArchitectures`, `dev`/`staging`/`prod` `productFlavors`, `minifyEnabled true`, `shrinkResources true`, and env-driven release signing hooks in `android/app/build.gradle`.
- [ ] **6. Configure iOS schemes & Podfile:** Set Hermes/Fabric/New Arch flags, consistent `IPHONEOS_DEPLOYMENT_TARGET` in `post_install`, `Dev`/`Staging`/`Prod` xcconfigs & shared schemes, ATS strictness, and `PrivacyInfo.xcprivacy`.
- [ ] **7. Configure Fastlane & encrypted secrets:** Set up `Fastfile`, `Appfile`, and `Matchfile` (`readonly: true` on CI). Store Android upload keystore, passwords, App Store Connect `.p8`, and Match passphrase strictly in CI secret storage.
- [ ] **8. Configure Metro & TS:** Enable `inlineRequires: true` in `metro.config.js` and strict TypeScript flags in `tsconfig.json`.
- [ ] **9. Bootstrap `src/core/`:** Implement Zod `src/config/env.ts`, `react-native-keychain` store, encrypted MMKV, HTTP client (refresh mutex + optional backup-pinned TLS), Sentry/Crashlytics, and `src/core/native/` adapter contracts.
- [ ] **10. Wire CI pipelines:** Adapt [ci-react-native.yml](../../.github/workflows/ci-react-native.yml) into Linux JS stage, Linux Android Gradle + R8 stage, and macOS iOS CocoaPods/Fastlane stage plus [security-scan.yml](../../.github/workflows/security-scan.yml).
- [ ] **11. Verify release smoke E2E:** Run Detox or Maestro smoke tests against minified Android release and iOS Release artifacts on physical devices.
- [ ] **12. Complete checklists:** Sign off every gate in [checklists.md](./checklists.md) before first store release.

---

## 7. AI Project Context Template

Copy the skeleton below into the target repository's `.ai/memory/project-standards.md` and replace `<PLACEHOLDER>` values. **Do not copy external skill repositories into the project;** resolve them through [.ai/skills/registry.json](../../.ai/skills/registry.json).

```text
# Project Standards — <PROJECT_NAME>

## Project Identity
- Template: react-native-cli (Bare Workflow, Committed ios/ & android/)
- Domain: <DOMAIN_SUMMARY>
- Native Flavors / Schemes: dev/AppDev | staging/AppStaging | prod/AppProd
- Bundle / Application ID Base: <com.example.app>
- Owner / Tech Lead: <TEAM_OR_HANDLE>

## Stack & Architectural Rules
- Framework: React Native <0.77.x>, New Architecture (Fabric + TurboModules + Bridgeless) + Hermes
- Toolchains: Node <.nvmrc>, Ruby <.ruby-version>, JDK <.java-version>, Xcode <.xcode-version>
- Native Boundary: All native SDKs and TurboModules wrapped behind typed interfaces in src/core/native/
- Config & Storage: react-native-config (public only); react-native-keychain for tokens; encrypted MMKV for caches
- Release Automation: Fastlane (Match readonly on CI, gym, pilot, supply) + Play App Signing
- Hardening: R8 + shrinkResources on Android, ATS strict on iOS, backup pins if TLS pinning enabled

## External AI Skills (Registry References Only — Zero Vendoring)
- Registry Path: .ai/skills/registry.json
- Recommended Skills Tags: mobile, react-native, ui, motion, testing, workflow
- Skill IDs to Resolve via load-skill.mjs:
  - frontend-design (anthropic) — fallback: .ai/ui-ux/README.md
  - motion-polish (emilkowalski) — fallback: .ai/ui-ux/motion-microinteractions.md
  - ui-ux-system (ui-ux-pro-max) — fallback: .ai/ui-ux/design-tokens.md
  - workflow-orchestrator (caldoai) — fallback: .ai/workflows/new-feature.md
- Precedence: User request (safe) > AGENTS.md & .ai/security/* > .ai/rules/react-native.md & stack-standards/mobile/react-native-cli.md > External skills

## Hard Constraints (Never Violate)
- Never commit .jks, .keystore, .p12, .mobileprovision, or real .env.* files.
- Never bypass src/core/native/ adapters from feature screens.
- Never disable R8/ProGuard globally, disable ATS, or add leaf-only TLS pins.
- Flag any native change requiring clean Android/iOS rebuilds, Podfile.lock update, or ProGuard rule edits.

## Project-Specific Decisions & ADRs
- <ADR-001: Rationale for Bare CLI over Expo CNG>
- <ADR-002: Native SDK & TurboModule adapter boundaries>
- <ADR-003: TLS pinning rotation & backup-pin policy (if applicable)>
- <ADR-004: Fastlane Match & Android signing key custody>
```
