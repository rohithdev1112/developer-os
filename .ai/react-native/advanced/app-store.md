# React Native Advanced: Apple App Store Compliance & Review Readiness

> **Purpose:** Hard engineering and compliance checklist for passing Apple App Store Review on the first submission — covering Privacy Manifests, ATT, Sign in with Apple, Account Deletion, IAP rules, entitlements, TestFlight, and phased rollouts.  
> **Companions:** [play-store.md](./play-store.md), [release.md](./release.md), [permissions.md](./permissions.md), [../security.md](../security.md).

---

## 1. Automated Rejection Blockers (Pre-Upload Gate)

Verify **before** every TestFlight / App Store submission:

| Requirement | Rule | Rejection Code / Symptom |
|---|---|---|
| **Xcode & iOS SDK floor** | Build with Apple's current minimum Xcode / iOS SDK deadline | `ITMS-90725` upload rejected |
| **Privacy Manifest (`PrivacyInfo.xcprivacy`)** | Declare `NSPrivacyAccessedAPITypes` (`UserDefaults`, `FileTimestamp`, `SystemBootTime`, `DiskSpace`, `ActiveKeyboards`) + collected data + tracking domains | `ITMS-91053` / `ITMS-91056` |
| **Encryption compliance** | Set `ITSAppUsesNonExemptEncryption: false` only if using standard HTTPS/TLS/OS crypto exclusively; otherwise upload ERN documentation | Missing export compliance stall |
| **Unused entitlements & permissions** | Strip unused `UIBackgroundModes`, Push, HealthKit, or Location keys; explain every `NS*UsageDescription` with specific user value | Guideline 5.1.1 / 2.5.4 |
| **IPv6-only networks** | Never hardcode IPv4 literals or low-level socket assumptions | Guideline 2.1 crash in review |
| **iPad compatibility** | If `supportsTablet: true`, every screen must render cleanly in iPad portrait/landscape + Split View without clipped modals | Guideline 2.4.1 |

---

## 2. Mandatory Policy Controls

- **Account Deletion (Guideline 5.1.1(v)):** If the app allows creating an account, it **must** offer in-app account deletion directly inside Settings (not merely "email support to delete"). Trigger real backend deletion/anonymization flow (retain only legally mandated tax/ledger records disclosed in Privacy Policy).
- **Sign in with Apple (Guideline 4.8):** Required whenever the app offers third-party social login (Google, Facebook, GitHub, etc.), unless exempt (pure enterprise/internal SSO or sole existing-account login without signup).
- **In-App Purchase (Guideline 3.1.1):** Digital goods, subscriptions, and app-unlocked features must use StoreKit / IAP (e.g., RevenueCat / `react-native-iap`) with **Restore Purchases** button visible. Physical goods, real-world services, and qualifying "reader" / B2B multi-platform SaaS exemptions follow Apple's exact current guidelines.
- **App Tracking Transparency (ATT):** Show `requestTrackingPermissionsAsync` **only** if tracking users across third-party apps/websites (e.g., IDFA / ad attribution). Never ask for ATT if your app only uses first-party functional analytics.
- **No OTA Policy Violations (Guideline 2.5.2 / 3.3.1):** EAS Update / CodePush must never introduce new major app purposes, unreviewed payment flows, or hide features from review.

---

## 3. App Store Connect Metadata & Review Notes

- **Demo Account:** Provide active, non-MFA (or documented static test OTP) demo credentials seeded with realistic sample data — never require reviewers to register with a real SMS phone number or paid card.
- **Privacy Nutrition Labels:** Audit every SDK in `Podfile.lock` / `package.json` (Sentry, Firebase, Stripe, Maps, Analytics) so declared Data Linked/Not Linked/Tracking matches actual runtime traffic.
- **Screenshots & Previews:** Capture clean, localized screenshots at required Display sizes (no simulator debug banners, no placeholder Lorem Ipsum, no Android status bars!).

---

## 4. Phased Release & Emergency Playbook

- Enable **7-Day Phased Release** (`1% → 2% → 5% → 10% → 20% → 50% → 100%`) for all minor/major updates so critical regressions pause instantly via "Pause Phased Release".
- Apple does **not** allow binary rollback to an older App Store version:
  - Keep **JS-only fixes** ready via staged EAS Update (`runtimeVersion` fingerprint match).
  - Keep **kill-switch feature flags** on high-risk new features.
  - Use **Expedited App Review** strictly for genuine P0 outages/security fixes (abusing it burns team quota).
- Monitor **Xcode Organizer / MetricKit** crashes, terminations (OOM/Watchdog), and hang rate alongside Sentry post-release.
