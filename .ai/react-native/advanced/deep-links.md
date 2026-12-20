# React Native Advanced: Deep Links, Universal Links & Android App Links

> **Purpose:** Production setup, domain verification (`apple-app-site-association` & `assetlinks.json`), cold/warm start routing, deferred deep links, auth-gated link continuation, and security hardening against link hijacking/open redirects.  
> **Companions:** [../navigation.md](../navigation.md), [../security.md](../security.md), [../expo.md](../expo.md), [notifications.md](./notifications.md).

---

## 1. Link Type Hierarchy

| Type | Format | Security & Reliability | Production Use |
|---|---|---|---|
| **iOS Universal Links** | `https://app.example.com/orders/123` | **Cryptographically verified** via HTTPS domain file; zero hijacking | **Primary standard** |
| **Android App Links** | `https://app.example.com/orders/123` (`autoVerify: true`) | **Cryptographically verified** via SHA-256 cert fingerprint; zero disambiguation dialog | **Primary standard** |
| **Custom URI Scheme** | `myapp://orders/123` | **Insecure** — any installed app can claim the scheme | Dev builds / legacy fallback only (never OAuth redirects in prod if App Links work) |

---

## 2. Server Verification Files (HTTPS, No Redirects, `200 OK`)

### iOS: `https://app.example.com/.well-known/apple-app-site-association`
Serve with `Content-Type: application/json`, **no `.json` extension**, **no HTTP 301/302 redirect**:

```json
{
  "applinks": {
    "details": [
      {
        "appIDs": ["TEAMID1234.com.company.app"],
        "components": [
          { "/": "/orders/*", "comment": "Order detail links" },
          { "/": "/invites/*", "comment": "Workspace invites" },
          { "/": "/auth/callback", "comment": "OAuth PKCE callback" },
          { "/": "/api/*", "exclude": true }
        ]
      }
    ]
  }
}
```

### Android: `https://app.example.com/.well-known/assetlinks.json`
Include **both** your **Play App Signing SHA-256 certificate fingerprint** (from Play Console → Setup → App integrity, NOT just local upload keystore!) and internal/debug SHA-256 fingerprints per environment host:

```json
[
  {
    "relation": ["delegate_permission/common.handle_all_urls"],
    "target": {
      "namespace": "android_app",
      "package_name": "com.company.app",
      "sha256_cert_fingerprints": [
        "AA:BB:CC:...:ZZ"
      ]
    }
  }
]
```

> **#1 Production Bug:** Developers register only their local upload keystore fingerprint in `assetlinks.json`. Once Google re-signs with Play App Signing, every App Link silently opens Chrome instead of the app.

---

## 3. Cold Start, Warm Start & Auth-Gated Routing

1. **Cold start (app killed):** Navigator has not mounted yet when OS delivers the URL. Buffer or let Expo Router / React Navigation `linking.getInitialURL()` resolve **after** splash screen & auth hydration finish.
2. **Warm start (app backgrounded):** Handled via `Linking.addEventListener('url', ...)` / Expo Router automatic listener.
3. **Unauthenticated user clicks protected link** (`/orders/uuid-123`):
   - Validate path against an **explicit internal allowlist** (prevents open redirects).
   - Store sanitized `pendingDeepLink` in memory (never raw arbitrary external URLs).
   - Complete sign-in / MFA flow.
   - Replace stack to `(app)` home + push validated target route (`pendingDeepLink`), then clear pending ref.
4. **Always provide a real web fallback.** Every Universal/App Link URL must render either the web page or a smart app-banner landing page when the user does not have the app installed.

---

## 4. Security Hardening Rules

- **Zod-validate every route segment and query param** (`orderId` must be UUID/expected format, `code`/`state` verified for OAuth).
- **Never execute side-effecting mutations automatically on GET deep link open** (e.g., auto-approving an invoice, auto-joining a workspace, or auto-deleting data from a link). Land on a confirmation screen requiring explicit user tap (prevents CSRF-via-link / email scanner prefetch execution).
- **Sanitize `returnTo` / redirect parameters:** Allow only relative paths matching `/^\/(?!\/)[a-zA-Z0-9\-_/]*$/`.

---

## 5. Verification Commands (Real Devices Only)

- **Android:**
  ```bash
  adb shell pm verify-app-links --re-verify com.company.app
  adb shell pm get-app-links com.company.app   # Must report: verified
  adb shell am start -W -a android.intent.action.VIEW -d "https://app.example.com/orders/123" com.company.app
  ```
- **iOS:**
  - Open URL from **Notes** or **Messages** (never paste directly into Safari address bar — same-domain navigation suppresses Universal Links).
  - Verify AASA cache with `curl -i https://app-site-association.cdn-apple.com/a/v1/app.example.com`.
  - Check **Settings → Developer → Universal Links → Diagnostics** on device.
