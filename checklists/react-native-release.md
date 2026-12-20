# React Native Store Release Checklist (iOS & Android)

Run before submitting any **Expo** or **Bare CLI** build to Apple App Store Connect or Google Play Console.

---

## Security & Privacy `[BLOCKER]`

- [ ] Zero secrets, private API keys, or admin credentials embedded in JS bundle, `app.json`, or native configs.
- [ ] All tokens, refresh tokens, and encryption keys stored exclusively in `expo-secure-store` / `react-native-keychain` (zero `AsyncStorage` auth tokens).
- [ ] Cleartext HTTP disabled in release builds (Android `usesCleartextTraffic="false"`, iOS App Transport Security enforced).
- [ ] Android/iOS signing keystores, `.p12`, and provisioning profiles stored strictly in protected CI secrets (never committed).
- [ ] App Privacy labels (Apple) & Data Safety form (Google Play) match **exact** collected data and third-party SDKs.
- [ ] Account deletion flow implemented in-app (mandatory per Apple & Google Play policies when account creation exists).
- [ ] Logout wipes tokens, resets query cache, and clears tenant-scoped local SQLite rows & temp files.

## Build, Performance & Offline QA `[HIGH]`

- [ ] Tested in **release mode** on physical mid-tier Android + current/older iOS devices (not just debug Simulator).
- [ ] Hermes enabled; startup time, navigation transitions, and FlashList scroll verified smooth with zero ANRs/red-screens.
- [ ] Safe-area insets, notches, Dynamic Island, edge-to-edge Android nav bar, and keyboard avoidance verified on small & large screens.
- [ ] Accessibility font scaling (`1.3x`–`1.5x`), screen reader labels, and contrast checked on primary flows.
- [ ] Offline/flaky-network mode tested: queued mutations sync idempotently, auth expiration pauses queue without silently discarding unsynced edits.
- [ ] Deep links / universal links verified via AASA (`apple-app-site-association`) and Android `assetlinks.json`.
- [ ] Minimum supported API version check / force-upgrade banner tested for future breaking changes.

## Store Metadata, Observability & Rollout `[HIGH]`

- [ ] Version name (`MAJOR.MINOR.PATCH`) and monotonic build number (`buildNumber` / `versionCode`) incremented.
- [ ] Crash reporting (Sentry / Crashlytics) configured with PII scrubbing and release source maps/dSYMs uploaded.
- [ ] Permissions requested just-in-time with clear rationale text and graceful permanently-denied recovery link.
- [ ] Store screenshots, changelog ("What's New"), and reviewer test credentials (non-prod/sandbox tenant, never real admin!) updated.
- [ ] Staged/phased rollout configured (e.g., `1% → 10% → 50% → 100%`) with crash-free session rate monitored (`>= 99.5%`).
- [ ] OTA updates (`expo-updates`) scoped **strictly** to compatible JS/asset runtime versions.
