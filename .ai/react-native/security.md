# React Native: Mobile Application Security (OWASP MASVS L2)

> **Purpose:** Defense-in-depth mobile security standard aligned with OWASP MASVS Level 2 & MASTG: storage encryption, network hardening, certificate pinning, WebView isolation, anti-tampering, clipboard/screenshot protection, and reverse-engineering realities.  
> **Companions:** [auth.md](./auth.md), [api.md](./api.md), [native-modules.md](./native-modules.md), [advanced/permissions.md](./advanced/permissions.md).

---

## 1. Fundamental Mobile Security Principle

**Client-side code is attacker-controlled.** Hermes bytecode, JS bundles, and native `.so`/Mach-O binaries can be disassembled, hooked (Frida/Objection), and inspected. Enforce **all** business rules, pricing, RBAC, tenant isolation, rate limits, and integrity checks on the server. Mobile controls provide **defense-in-depth** and protect the user's device/session.

---

## 2. Storage & Data Leakage Protection

| Data Class | Allowed Storage | Forbidden |
|---|---|---|
| Refresh token / signing key / DB encryption key | `expo-secure-store` / `react-native-keychain` | `AsyncStorage`, MMKV plain, JS globals persisted |
| Offline PII / enterprise records | SQLCipher-encrypted SQLite (`op-sqlite`/WatermelonDB w/ key in Keychain) | Plaintext SQLite, unencrypted JSON files |
| Non-sensitive UI prefs | MMKV / `AsyncStorage` | Tokens, secrets, card numbers, SSNs |
| Ephemeral media (KYC selfie, check scan) | App private cache dir, **delete immediately after upload** | Public Photo Library / external Downloads |

- **Disable Cloud Backup of Sensitive Data:** Android `android:allowBackup="false"` (plus explicit `dataExtractionRules` for Android 12+ device-to-device transfer). iOS: mark sensitive cached files `NSURLIsExcludedFromBackupKey`.
- **Keyboard & Clipboard Hygiene:** Set `autoCorrect={false}`, `spellCheck={false}` on secret inputs; never auto-copy OTPs/recovery codes to clipboard; on Android 13+/iOS 16+ use sensitive clipboard hints (`ClipDescription.EXTRA_IS_SENSITIVE`).
- **Screenshot / Task-Switcher Redaction:** Apply blur/cover overlay on `AppState !== 'active'` for financial/health/admin screens; evaluate `FLAG_SECURE` on Android for PIN/recovery-phrase/banking screens.

---

## 3. Network Security & Certificate Pinning

- **Zero cleartext HTTP in release:**
  - Android `network_security_config.xml`: `<base-config cleartextTrafficPermitted="false" />`. Allow `10.0.2.2` / `localhost` **strictly** in `debug/` variant.
  - iOS `Info.plist`: No `NSAllowsArbitraryLoads: true`.
- **Certificate / Public-Key Pinning (SPKI):** Required for fintech, banking, healthcare, and high-value enterprise apps.
  - Pin **SHA-256 hash of the Subject Public Key Info (SPKI)** (or issuing intermediate CA key), **never** the leaf certificate alone without backup pins.
  - Always ship **at least 2 pins**: active key + offline backup/next-rotation key, plus a **pin expiration / remote kill-switch fallback strategy** so an emergency CA compromise rotation cannot brick installed clients forever.
  - Enforce pinning in native TLS layer (OkHttp `CertificatePinner` on Android, `TrustKit` / `URLSession` delegate on iOS) — never JS-only checks.

---

## 4. WebView Hardening (Default Deny)

Avoid `WebView` whenever native UI or `ASWebAuthenticationSession` / Chrome Custom Tabs suffices. When required (e.g., hosted PSP checkout, legal docs):

- **Strict origin allowlist** in `onShouldStartLoadWithRequest` — block arbitrary redirects, `file://`, `content://`, `intent://`, and `javascript:` schemes.
- Disable file/universal access: `allowFileAccess={false}`, `allowUniversalAccessFromFileURLs={false}`, `allowFileAccessFromFileURLs={false}`, `javaScriptCanOpenWindowsAutomatically={false}`.
- Restrict `originWhitelist={['https://trusted.example.com']}`.
- **Never expose raw `postMessage` bridge actions** (e.g., "read token", "execute native API") to untrusted origins; validate `event.nativeEvent.url` origin before processing every message.
- Keep `mixedContentMode="never"` on Android.

---

## 5. Deep Links, Intents & IPC Safety

- Validate **every** deep-link parameter with Zod before passing to queries/navigation.
- Prefer **Universal Links (iOS) / App Links (Android)** (`autoVerify: true`) over custom URI schemes (`myapp://`), which any malicious app on the device can register and hijack.
- On Android, explicitly set `android:exported="false"` on internal Activities, Services, Receivers, and ContentProviders.

---

## 6. Device Integrity, Root/Jailbreak & RASP

For high-risk apps (payments, crypto, corporate MDM, exam/proctoring):
- Use **server-verified hardware attestation**:
  - Android: **Play Integrity API** (verify nonce + verdict on backend).
  - iOS: **App Attest** (DCAppAttestService, verify attestation/assertion on backend).
- Do **not** rely solely on trivial JS jailbreak detectors (easily bypassed in minutes with Frida). Pair attestation signals with backend risk scoring and step-up MFA rather than hard-locking legitimate power users with brittle heuristics.

---

## 7. Build & Supply-Chain Hardening

- **Disable Hermes/JS dev flags** in release; strip all `console.*` calls in production Babel config (except routed structured logger with PII redaction).
- **Never commit secrets** (`gitleaks` pre-commit + CI gate); verify bundle contents periodically (`npx react-native-bundle-visualizer` + `strings` scan on release `.apk`/`.ipa`).
- **Android R8 / ProGuard:** `minifyEnabled true`, `shrinkResources true`.
- **iOS:** Verify `NSPrivacyManifest` accuracy; verify no stray debug entitlements (`get-task-allow: false` in release).
- **Pin dependencies** with committed lockfile (`pnpm-lock.yaml` / `Gemfile.lock`); audit regularly via `pnpm audit --prod` and Dependabot/Renovate.
