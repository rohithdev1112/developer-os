# Folder Structure Blueprint: React Native CLI (Bare Workflow, Enterprise)

> **Scope:** Bare React Native (TypeScript, New Architecture / Fabric + TurboModules, Hermes) for apps requiring custom native SDKs (BLE, payments/NFC, custom video/crypto modules, MDM, strict native build control).

---

## 1. Canonical Directory Tree

```text
mobile-rn-cli/
├── android/                                  # Native Kotlin/Gradle ( flavors: dev, staging, prod )
│   └── app/src/main/
├── ios/                                      # Native Swift/Obj-C++ / Podfile ( schemes: Dev/Staging/Prod )
│   └── AppName/
├── src/
│   ├── app/
│   │   ├── App.tsx                           # Root composition, ErrorBoundary, Splash, GestureHandler
│   │   ├── navigation/
│   │   │   ├── root-navigator.tsx            # Auth vs Main stack switch
│   │   │   ├── linking.ts                    # Validated deep-link / universal-link config
│   │   │   └── types.ts                      # Typed param lists
│   │   └── providers/
│   ├── config/
│   │   └── env.ts                            # react-native-config validated via Zod (public only!)
│   ├── core/
│   │   ├── api/                              # Axios/fetch + refresh mutex + SSL pinning hook
│   │   ├── security/
│   │   │   ├── keychain.store.ts             # react-native-keychain (biometric/hardware backed)
│   │   │   └── jailbreak-signal.ts           # Risk telemetry (server decides sensitive actions)
│   │   ├── storage/mmkv.ts                   # Fast encrypted MMKV for non-secret caches
│   │   ├── native/                           # Typed TurboModule / native bridge wrappers
│   │   └── theme/
│   ├── components/ui/
│   └── features/
│       └── <feature>/
│           ├── api/
│           ├── components/
│           ├── hooks/
│           ├── screens/
│           ├── schemas/
│           └── index.ts
├── __tests__/                                # Jest + React Native Testing Library
├── e2e/                                      # Detox or Maestro suites
├── metro.config.js
├── babel.config.js
├── tsconfig.json
└── package.json
```

---

## 2. Native & Bare-Workflow Standards

| Concern | Standard |
|---|---|
| **Secret & Token Storage** | `react-native-keychain` with `ACCESSIBLE.WHEN_UNLOCKED_THIS_DEVICE_ONLY` (never `AsyncStorage`, never unencrypted MMKV for tokens). |
| **Native Modules** | Wrap every native SDK/TurboModule behind a TypeScript interface in `src/core/native/` so unit tests and feature screens remain hardware-independent. |
| **Build Flavors / Schemes** | Maintain strict `dev` / `staging` / `prod` Android productFlavors and iOS xcconfig/Schemes with distinct `applicationId` / bundle IDs so all 3 install side-by-side. |
| **Certificate Pinning / TLS** | Enforce HTTPS/ATS (`NSAllowsArbitraryLoads = false`); if pinning certs for fintech/enterprise, always pin **backup/intermediate** key with remote expiry alert to avoid bricking app on rotation. |
| **Hermes Performance** | Keep JS bundles lean; avoid heavy Node polyfills or giant moment/lodash imports; profile 60/120fps frames and memory leaks on low-end Android devices. |
| **Release Signing** | Store Android release keystore & iOS distribution certs in CI secrets / Fastlane Match (encrypted repo) — **never** commit `.jks`, `.keystore`, `.p12`, or `.mobileprovision`. |
| **ProGuard / R8 & dSYM** | Enable R8 shrinking on Android release builds and upload ProGuard mapping + iOS dSYMs to Sentry/Crashlytics on every CI build. |

---

## 3. Verification Checklist

- [ ] Zero native signing keys or credentials committed in `android/` or `ios/`.
- [ ] All native SDK calls isolated behind typed wrappers in `src/core/native/`.
- [ ] Debug logs, Flipper/dev-menu hooks, and mock auth flags stripped in release builds.
- [ ] Android R8/ProGuard rules tested against actual release APK/AAB (not just debug JS!).
- [ ] Cold start time, list scroll FPS, and offline recovery verified on physical mid/low-tier devices.
