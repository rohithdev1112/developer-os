# React Native: Full Repository, Monorepo & Native Project Layout

> **Purpose:** Complete repository topology for standalone React Native apps and pnpm/Turborepo monorepos, native `ios/` & `android/` directory discipline, root configs, and CI/CD structure.  
> **Companions:** [file-structure.md](./file-structure.md) (per-file naming & module exports), [folder-structure.md](./folder-structure.md) (feature-first `src/` hierarchy), [cli.md](./cli.md), [expo.md](./expo.md).

---

## 1. Standalone Mobile Repository Layout

```text
my-mobile-app/
├── .github/workflows/           # ci.yml, eas-build.yml, native-release.yml, security.yml
├── .maestro/                    # E2E YAML flows & subflows (smoke/, regression/)
├── android/                     # Bare CLI committed; Expo CNG gitignored!
│   ├── app/
│   │   ├── src/
│   │   │   ├── main/            # AndroidManifest.xml, MainActivity.kt, MainApplication.kt
│   │   │   ├── dev/             # google-services.json, res/values/strings.xml
│   │   │   ├── staging/
│   │   │   └── prod/
│   │   ├── build.gradle         # Signing, productFlavors, R8/ProGuard config
│   │   └── proguard-rules.pro
│   ├── gradle/wrapper/
│   ├── build.gradle
│   ├── gradle.properties        # newArchEnabled, hermesEnabled, JVM flags
│   └── settings.gradle
├── ios/                         # Bare CLI committed; Expo CNG gitignored!
│   ├── MyApp/
│   │   ├── AppDelegate.swift    # RN 0.77+ Swift AppDelegate (or .mm on older)
│   │   ├── Info.plist
│   │   ├── PrivacyInfo.xcprivacy # Mandatory Apple Privacy Manifest
│   │   └── MyApp.entitlements   # Associated Domains, Push, Keychain groups
│   ├── MyApp.xcworkspace        # Always open workspace, never .xcodeproj
│   ├── Podfile
│   └── Podfile.lock             # Always commit when ios/ is committed
├── fastlane/                    # Bare CLI automated match/gym/supply lanes
├── plugins/                     # Expo custom config plugins (CNG only)
├── src/                         # Application code (see folder-structure.md)
├── .env.example                 # Documented public keys only (zero real secrets)
├── .nvmrc                       # Node 22 LTS
├── .ruby-version                # Ruby 3.3 (CocoaPods / Fastlane)
├── app.config.ts                # Expo dynamic config
├── babel.config.js
├── eas.json                     # Expo EAS Build / Submit / Update profiles
├── eslint.config.mjs            # Flat ESLint config w/ boundary & cycle rules
├── Gemfile / Gemfile.lock
├── jest.config.ts
├── metro.config.js
├── package.json
├── pnpm-lock.yaml
└── tsconfig.json
```

---

## 2. Monorepo Layout (Web + Mobile + Shared Packages)

When sharing domain logic, API clients, and validation schemas across Next.js web, React Native mobile, and Node.js backend:

```text
company-monorepo/
├── apps/
│   ├── mobile/                  # Expo SDK 52+ or Bare RN CLI app
│   ├── web/                     # Next.js App Router
│   └── api/                     # Backend service (Node/Express/Fastify)
├── packages/
│   ├── contracts/               # OpenAPI-generated types + Zod DTO schemas (pure TS)
│   ├── domain/                  # Pure business rules (money, tax, state machines — zero DOM/RN)
│   ├── design-tokens/           # Platform-agnostic token JSON/TS (consumed by web & RN theme.md)
│   ├── api-client/              # Core transport-agnostic request builders
│   ├── eslint-config/           # Shared ESLint flat configs
│   └── tsconfig/                # Base, next, react-native strict tsconfigs
├── pnpm-workspace.yaml
├── turbo.json
└── package.json
```

### Monorepo Engineering Invariants
- **Single React / React Native version** at workspace alignment to prevent invalid hook calls and duplicate native module registration.
- **Metro monorepo resolution:** For Expo SDK 52+, Metro auto-detects pnpm/Turborepo workspaces. On custom setups, explicitly configure `watchFolders` and `nodeModulesPaths` (both app `node_modules` and root `node_modules`) in `metro.config.js`.
- **Zero DOM leakage in shared packages:** `packages/contracts`, `packages/domain`, and `packages/design-tokens` must never import `react-dom`, `window`, `document`, `node:fs`, or `react-native`. Enforce via TypeScript `lib` restrictions and unit tests.
- **Package exports:** Prefer `"exports"` pointing to clean ESM/TS source or compiled outputs with `types` declared; verify Metro `unstable_enablePackageExports` compatibility with all workspace dependencies.

---

## 3. Native Source Files That Must Never Drift

| File | Rule |
|---|---|
| `ios/PrivacyInfo.xcprivacy` | Required by Apple for Required Reason APIs (`UserDefaults`, `FileTimestamp`, `SystemBootTime`, `DiskSpace`). Audit after every SDK upgrade. |
| `android/app/src/main/res/xml/network_security_config.xml` | Disallow cleartext traffic in release; allow localhost cleartext strictly in `debug/` variant overlay. |
| `android/app/src/main/AndroidManifest.xml` | Set `android:allowBackup="false"` (or explicit `dataExtractionRules`), `android:exported` explicit on all components. |
| `ios/MyApp/MyApp.entitlements` | Match `aps-environment`, `associated-domains`, and `keychain-access-groups` strictly per build flavor. |
| `.gitignore` | Always exclude `.env.local`, `*.jks`, `*.keystore`, `*.p8`, `*.p12`, `*.mobileprovision`, `GoogleService-Info.plist` (if environment-injected), and `ios/Pods/` (keep `Podfile.lock`). |

---

## 4. `tsconfig.json` Strictness Floor

```json
{
  "extends": "expo/tsconfig.base",
  "compilerOptions": {
    "strict": true,
    "noUncheckedIndexedAccess": true,
    "exactOptionalPropertyTypes": true,
    "noImplicitOverride": true,
    "noFallthroughCasesInSwitch": true,
    "forceConsistentCasingInFileNames": true,
    "baseUrl": ".",
    "paths": { "@/*": ["src/*"] }
  },
  "include": ["src", "app.config.ts", ".expo/types/**/*.ts", "expo-env.d.ts"]
}
```
