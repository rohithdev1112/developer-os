# React Native Advanced: Release Engineering, CI/CD, OTA & Rollback

> **Purpose:** Unified production release pipeline covering semantic versioning, build numbering, native-vs-OTA decision trees, changelog/symbolication automation, staged rollouts, minimum-supported-version force upgrades, and incident rollback runbooks.  
> **Companions:** [app-store.md](./app-store.md), [play-store.md](./play-store.md), [testing.md](./testing.md), [../expo.md](../expo.md), [../cli.md](../cli.md).

---

## 1. Versioning & Build Numbering Contract

- **Marketing Version (`version` / `CFBundleShortVersionString` / `versionName`):** SemVer `MAJOR.MINOR.PATCH` (e.g., `2.4.1`).
- **Build Number (`buildNumber` / `CFBundleVersion` / `versionCode`):** Strictly monotonic positive integer auto-incremented by CI/EAS (`appVersionSource: "remote"` or CI run counter). Never reuse a build number already uploaded to App Store Connect or Play Console.
- **OTA Runtime Compatibility (`runtimeVersion`):** Derived automatically via Expo **`fingerprint` policy** (or strict native hash in Bare CLI). Any change touching `ios/`, `android/`, native packages, config plugins, Hermes, or RN version **must** produce a new native binary — **never** push an OTA JS bundle across mismatched native runtimes.

---

## 2. Native Binary Release vs OTA Update Decision Tree

| Change Type | Delivery Path | Rationale |
|---|---|---|
| JS/TS bug fix, copy change, style tweak, safe feature flag toggle | **EAS Update / OTA** (staged rollout) | Instant delivery, zero native ABI change |
| New native library, permission, icon/splash, SDK upgrade, Config Plugin edit | **Full Native Build** (Store submission) | Modifies native binary / entitlements / runtime fingerprint |
| Major feature launch altering app purpose or payment flow | **Full Native Build** (Store submission) | Store review compliance (Apple 2.5.2 / Play policy) |
| Emergency P0 JS crash/security bug on live binary | **OTA Hotfix** (rollout 10% → 100%) + follow-up native build if needed | Fastest MTTR while respecting review rules |

---

## 3. End-to-End Release Pipeline Gates

Every release candidate tag (`vMAJOR.MINOR.PATCH`) executes:

1. **Static & Unit Gate:** `pnpm lint`, `pnpm typecheck`, `pnpm test --coverage`, `gitleaks detect`, `pnpm audit --prod` (fail on high/critical unwaived CVEs), `npx expo-doctor` (Expo).
2. **Release Artifact Build:**
   - Android: Signed `.aab` + R8 `mapping.txt` + native `.so` debug symbols.
   - iOS: Signed `.ipa` + `.dSYM` archive.
   - JS Bundles: Hermes bytecode + source maps (archived privately — never shipped inside binary).
3. **Observability Symbolication Gate:** Upload source maps, dSYMs, and `mapping.txt` tagged with exact `release` + `dist` (`com.company.app@2.4.1+142`) to Sentry / Crashlytics. Confirm upload exits `0`.
4. **Automated Smoke Test Gate:** Run Maestro/Detox critical-path suite against the **exact compiled release/staging artifact** (login, core transaction, deep link, logout).
5. **Internal Distribution:** Publish to TestFlight Internal + Play Internal Testing; run brief manual exploratory checklist on **1 physical iOS + 1 low-end Android**.
6. **Staged Production Rollout:**
   - iOS: App Store Connect **7-Day Phased Release**.
   - Android: Play Store staged rollout `5% → 20% → 50% → 100%` (minimum 24h soak per tier unless P0 hotfix).
   - OTA: `--rollout-percentage 10` → 1–2h soak → `50%` → `100%`.

---

## 4. Force Upgrade & API Backward Compatibility

Mobile users stay on old binaries for weeks/months. **Never break live API payloads without a deprecation window.**

- **API Versioning:** Support at least N-1 and N-2 mobile releases simultaneously; use additive JSON fields and `/api/v2/` for breaking contracts.
- **Server-Driven Version Policy (`GET /api/v1/app-config`):**
  ```json
  {
    "ios": { "minSupportedVersion": "2.1.0", "latestVersion": "2.4.1", "storeUrl": "https://apps.apple.com/..." },
    "android": { "minSupportedVersion": "2.1.0", "latestVersion": "2.4.1", "storeUrl": "https://play.google.com/..." },
    "maintenanceMode": false
  }
  ```
  - `current < latest` → dismissible soft-update banner.
  - `current < minSupported` → blocking upgrade screen (reserved strictly for critical security bugs, broken legal terms, or sunsetted APIs).
  - Always fail **open** if `/app-config` request fails offline so transient network issues never lock users out with a fake upgrade wall.

---

## 5. Emergency Rollback Runbook (First 15 Minutes)

1. **Halt expansion immediately:** Pause iOS Phased Release / Halt Play Store staged rollout / cancel OTA rollout.
2. **Disable offending feature:** Flip remote feature flag (kill switch) for instant zero-build mitigation.
3. **If JS-only regression:** Execute `eas update:rollback` (or republish last known-good commit to the production channel).
4. **If native regression:** Branch from previous green tag, cherry-pick/revert fix, bump `versionCode`/`buildNumber`, submit emergency hotfix (request Apple Expedited Review only for genuine P0 outages).
5. **Postmortem:** Capture root cause, why CI/Maestro missed it, crash-free delta, and preventive gate within 48 hours.
