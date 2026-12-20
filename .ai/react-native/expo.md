# React Native: Expo SDK 52+, CNG & EAS Production Guide

> **Purpose:** Production architecture for Expo SDK 52+, Continuous Native Generation (CNG / Prebuild), Development Builds, dynamic `app.config.ts`, EAS Build/Submit/Update, and runtime version safety.  
> **Companions:** [react-native-cli.md](./react-native-cli.md), [cli.md](./cli.md), [navigation.md](./navigation.md), [advanced/release.md](./advanced/release.md).

---

## 1. Core Architectural Model

- **Development Builds over Expo Go.** Expo Go is strictly for rapid prototyping. Production apps use `expo-dev-client` custom dev builds matching exact native modules, SDKs, Hermes flags, and New Architecture settings.
- **Continuous Native Generation (CNG).** Treat `ios/` and `android/` as build artifacts (`.gitignore`d). Express all native edits declaratively via `app.config.ts` and custom **Expo Config Plugins** so RN/Expo SDK upgrades remain repeatable and conflict-free.
- **New Architecture Enabled.** Expo SDK 52+ ships New Architecture (Fabric + TurboModules + Bridgeless) enabled by default; audit every third-party native library against React Native Directory before upgrading.

---

## 2. Dynamic `app.config.ts` Multi-Environment Pattern

Never hardcode secrets or single-env bundle IDs in static `app.json`.

```ts
// app.config.ts
import type { ConfigContext, ExpoConfig } from 'expo/config';

type AppVariant = 'development' | 'staging' | 'production';

const VARIANT = (process.env.APP_VARIANT ?? 'development') as AppVariant;

const VARIANT_CONFIG: Record<AppVariant, { name: string; bundleId: string; scheme: string; host: string }> = {
  development: {
    name: 'App (Dev)',
    bundleId: 'com.company.app.dev',
    scheme: 'companyapp-dev',
    host: 'dev.app.company.com',
  },
  staging: {
    name: 'App (Staging)',
    bundleId: 'com.company.app.staging',
    scheme: 'companyapp-staging',
    host: 'staging.app.company.com',
  },
  production: {
    name: 'App',
    bundleId: 'com.company.app',
    scheme: 'companyapp',
    host: 'app.company.com',
  },
};

export default ({ config }: ConfigContext): ExpoConfig => {
  const active = VARIANT_CONFIG[VARIANT];
  return {
    ...config,
    name: active.name,
    slug: 'company-app',
    version: '1.4.0',
    orientation: 'portrait',
    scheme: active.scheme,
    newArchEnabled: true,
    userInterfaceStyle: 'automatic',
    runtimeVersion: {
      policy: 'fingerprint', // Auto-hashes native deps/config to prevent incompatible OTA crashes
    },
    ios: {
      bundleIdentifier: active.bundleId,
      supportsTablet: true,
      associatedDomains: [`applinks:${active.host}`],
      privacyManifests: {
        NSPrivacyTracking: false,
        NSPrivacyAccessedAPITypes: [
          {
            NSPrivacyAccessedAPIType: 'NSPrivacyAccessedAPICategoryUserDefaults',
            NSPrivacyAccessedAPITypeReasons: ['CA92.1'],
          },
        ],
      },
      config: { usesNonExemptEncryption: false },
    },
    android: {
      package: active.bundleId,
      allowBackup: false,
      edgeToEdgeEnabled: true,
      intentFilters: [
        {
          action: 'VIEW',
          autoVerify: true,
          data: [{ scheme: 'https', host: active.host, pathPrefix: '/app' }],
          category: ['BROWSABLE', 'DEFAULT'],
        },
      ],
    },
    plugins: [
      'expo-router',
      ['expo-secure-store', { faceIDPermission: 'Unlock your account securely.' }],
      'expo-font',
      'expo-localization',
      './plugins/withAndroidSecurityNetworkConfig',
    ],
    updates: {
      url: 'https://u.expo.dev/<PROJECT_ID>',
      checkAutomatically: 'ON_LOAD',
      fallbackToCacheTimeout: 0, // Never block cold start on OTA network download
    },
    extra: {
      eas: { projectId: '<PROJECT_ID>' },
      variant: VARIANT,
      // ONLY public values here — anything in extra is readable in the shipped binary
    },
  };
};
```

---

## 3. Environment Variables & Secrets Rule

- `EXPO_PUBLIC_*` variables are **inlined into the JS bundle in plaintext**. Use them strictly for public endpoints, Sentry DSNs, feature-flag client keys, and analytics write keys.
- Signing credentials, Google Service Account JSON, APNs `.p8` keys, and Sentry auth tokens belong in **EAS Secrets / CI encrypted variables** (file or string scope) and never in `.env` committed to Git.

---

## 4. `eas.json` Build & Submit Profiles

```json
{
  "cli": { "version": ">= 12.0.0", "appVersionSource": "remote" },
  "build": {
    "development": {
      "developmentClient": true,
      "distribution": "internal",
      "channel": "development",
      "env": { "APP_VARIANT": "development" },
      "ios": { "simulator": true }
    },
    "staging": {
      "distribution": "internal",
      "channel": "staging",
      "env": { "APP_VARIANT": "staging" },
      "autoIncrement": true,
      "android": { "buildType": "apk" }
    },
    "production": {
      "distribution": "store",
      "channel": "production",
      "env": { "APP_VARIANT": "production" },
      "autoIncrement": true,
      "android": { "buildType": "app-bundle" }
    }
  },
  "submit": {
    "production": {
      "ios": { "ascAppId": "<APP_STORE_CONNECT_ID>", "appleTeamId": "<TEAM_ID>" },
      "android": { "track": "internal", "releaseStatus": "draft" }
    }
  }
}
```

---

## 5. EAS Update (OTA) Operational Guardrails

- **Store compliance:** OTA updates may modify JS/TS and bundled assets only. Never bypass App Store / Play Store review by dynamically adding undisclosed features, payment methods, or new native permissions.
- **Fingerprint runtime versioning:** Use `"policy": "fingerprint"` so any change to native modules, plugins, or SDK version automatically bumps `runtimeVersion` and prevents JS-to-native ABI mismatch crashes.
- **Non-blocking rollout:** Keep `fallbackToCacheTimeout: 0`. Apply downloaded updates on next cold start or prompt via an in-app banner for critical hotfixes.
- **Staged rollout & rollback:** Ship OTA updates to a percentage (`--rollout-percentage 10`), monitor crash-free sessions for 1–2 hours, expand to 100%, or execute `eas update:rollback` immediately on regression.

---

## 6. Custom Config Plugin Hygiene

- Make every plugin **idempotent** (safe to run `npx expo prebuild --clean` repeatedly without duplicating XML nodes or Podfile lines).
- Prefer typed modifiers (`withAndroidManifest`, `withInfoPlist`, `withEntitlementsPlist`, `withAppBuildGradle`).
- Unit-test complex regex/XML mutations against fixture manifests.
- Run `npx expo-doctor` in CI on every PR modifying `package.json` or `app.config.ts`.
