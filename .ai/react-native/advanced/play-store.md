# React Native Advanced: Google Play Store Compliance & Release Gates

> **Purpose:** Hard engineering and compliance checklist for Google Play Console submissions — covering AAB/16 KB page-size alignment, Target SDK requirements, Play App Signing, Data Safety, Play Integrity, Android Vitals thresholds, and staged track promotion.  
> **Companions:** [app-store.md](./app-store.md), [release.md](./release.md), [permissions.md](./permissions.md), [../security.md](../security.md).

---

## 1. Mandatory Technical Requirements (Pre-Upload Gate)

| Requirement | Standard | Failure Impact |
|---|---|---|
| **Artifact Format** | Android App Bundle (`.aab`) only — never raw APK for production store | Upload rejected |
| **Target SDK (`targetSdkVersion`)** | Match Google Play's current required annual API level (API 35+ for Android 15 edge-to-edge compliance) | Updates blocked |
| **16 KB Memory Page Size** | Native `.so` libraries must be 16 KB page-aligned (Android 15/16 Play mandate; RN 0.77+ / updated NDK r27+) | Review warning / future block |
| **64-bit ABI support** | Always include `arm64-v8a` (plus `armeabi-v7a` for legacy 32-bit reach if needed) | Upload rejected |
| **Play App Signing** | Enabled with separate CI Upload Key (`keystore` never committed) | Unrecoverable key loss risk |
| **R8 Mapping & Native Symbols** | Upload `mapping.txt` and debug symbol zip (`.so`) to Play Console AND Sentry/Crashlytics | Unsymbolicated crashes/ANRs |

---

## 2. Policy & Declaration Compliance

- **Data Safety Form:** Audit every SDK (analytics, crash reporting, payment, maps, ads) for collected/shared data types, encryption-in-transit, and deletion ability. Mismatch between runtime network behavior and Data Safety declaration triggers suspension.
- **Account Deletion Policy:** Apps supporting account creation **must** provide **both**:
  1. In-app account deletion path, AND
  2. External **web URL** allowing users to request account/data deletion without reinstalling the app (entered in Play Console).
- **Restricted Permissions Declarations:** Sensitive permissions (Background Location, All Files Access, Foreground Services, Full-Screen Intent, Photo/Video broad access) require written justification + recorded demo video matching real UI.
- **Foreground Service Types (Android 14+):** Every `<service>` using `startForeground` must declare an exact `foregroundServiceType` (`location`, `dataSync`, `camera`, `mediaPlayback`, etc.) with matching manifest permission and Play Console declaration.
- **Advertising ID (`AD_ID`):** Declare accurately in Play Console; strip `com.google.android.gms.permission.AD_ID` via `blockedPermissions` / `tools:node="remove"` if not running ads/attribution.

---

## 3. Android Vitals Bad-Behavior Thresholds (Release Blockers)

Google Play demotes search ranking and flags apps crossing these rolling 28-day thresholds:

| Metric | Bad-Behavior Threshold | Target Engineering SLO |
|---|---|---|
| **User-perceived crash rate** | `>= 1.09%` (overall) / `>= 8%` (per device) | **`< 0.5%`** (crash-free `>= 99.5%`) |
| **User-perceived ANR rate** | `>= 0.47%` (overall) / `>= 8%` (per device) | **`< 0.20%`** |
| **Slow cold start** | `> 5s` | **`< 2.0s`** P75 |
| **Slow / frozen frames** | Frozen frames `>= 0.1%` (>700ms) | **0%** frozen frames on core flows |

- Always inspect **Pre-launch Report** (automated Robo-crawl on physical Firebase Test Lab devices) in Play Console for accessibility issues, crashes, security warnings, and screenshot anomalies before promoting to production.

---

## 4. Track Promotion & Rollout Discipline

```text
Internal Testing (instant, CI auto-upload, QA/eng)
  └── Closed Testing / Beta (dogfooding, product stakeholders, Maestro pass)
        └── Production Staged Rollout: 5% ──(24h clean)──► 20% ──(24h)──► 50% ──(48h)──► 100%
```

- **Note on new personal developer accounts:** Account testing mandates (e.g., 12–20 opted-in testers for 14 days) apply to personal accounts — organizations should register under a verified **Organization** account.
- **Rollback reality:** Google Play cannot downgrade an already-updated user's installed binary to a lower `versionCode`. Halt rollout immediately at 5%/20% if Sentry or Android Vitals spikes, then ship a higher `versionCode` hotfix (or staged EAS Update for JS-only fixes).
- Verify `versionCode` increments monotonically and strictly uniquely across all flavors sharing a package name.
