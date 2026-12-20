# React Native: Authentication, Session & Token Security

> **Purpose:** Production OAuth 2.1 / OIDC (PKCE), session lifecycle, single-flight token refresh, biometric step-up, hardware-backed storage, and multi-tenant logout hygiene for React Native.  
> **Companions:** [api.md](./api.md), [security.md](./security.md), [navigation.md](./navigation.md), [advanced/permissions.md](./advanced/permissions.md).

---

## 1. Threat Model & Non-Negotiables

Mobile binaries are untrusted clients; anything in JS bundles or unencrypted disk is extractable.

- **Never store tokens in `AsyncStorage`, MMKV (unencrypted), Zustand persisted plain JSON, or Redux Persist.** Use `expo-secure-store` (iOS Keychain / Android Keystore-backed EncryptedSharedPreferences) or `react-native-keychain`.
- **Never embed OAuth `client_secret` in the app.** Use Authorization Code Flow with **PKCE (`S256`)** via system browser (`ASWebAuthenticationSession` / Chrome Custom Tabs), never an embedded `WebView`.
- **Short-lived access tokens (5–15 min) + rotating opaque refresh tokens** with server-side reuse detection.
- **Biometrics are a local unlock gate, not standalone auth.** Bind biometric unlock to a Keychain/Keystore-protected secret (`biometryCurrentSet` / `BIOMETRIC_STRONG`), never a boolean flag like `isBiometricPassed = true`.
- **Zero stale cross-user data.** On logout or refresh failure, purge QueryClient cache, MMKV user namespaces, temp files, push token binding, and Keychain entries atomically.

---

## 2. Token Storage Abstraction

```ts
// src/shared/auth/tokenStorage.ts
import * as SecureStore from 'expo-secure-store';
import { Platform } from 'react-native';

const KEYS = {
  REFRESH_TOKEN: 'auth.refresh_token.v1',
  ACCESS_TOKEN: 'auth.access_token.v1',
  SESSION_META: 'auth.session_meta.v1',
} as const;

const BASE_OPTIONS: SecureStore.SecureStoreOptions = {
  keychainAccessible: SecureStore.WHEN_UNLOCKED_THIS_DEVICE_ONLY,
};

// Keep access token primarily in memory; persist only if background silent tasks require it.
let inMemoryAccessToken: string | null = null;

export const tokenStorage = {
  getAccessToken(): string | null {
    return inMemoryAccessToken;
  },
  setAccessToken(token: string | null): void {
    inMemoryAccessToken = token;
  },
  async getRefreshToken(): Promise<string | null> {
    return SecureStore.getItemAsync(KEYS.REFRESH_TOKEN, BASE_OPTIONS);
  },
  async setRefreshToken(token: string): Promise<void> {
    await SecureStore.setItemAsync(KEYS.REFRESH_TOKEN, token, BASE_OPTIONS);
  },
  async clearAll(): Promise<void> {
    inMemoryAccessToken = null;
    await Promise.all([
      SecureStore.deleteItemAsync(KEYS.REFRESH_TOKEN, BASE_OPTIONS),
      SecureStore.deleteItemAsync(KEYS.ACCESS_TOKEN, BASE_OPTIONS),
      SecureStore.deleteItemAsync(KEYS.SESSION_META, BASE_OPTIONS),
    ]);
  },
  // High-assurance biometric-bound secret (e.g., signing/unlock key)
  async setBiometricSecret(key: string, value: string): Promise<void> {
    await SecureStore.setItemAsync(key, value, {
      ...BASE_OPTIONS,
      requireAuthentication: true,
      authenticationPrompt: 'Authenticate to unlock your account',
      ...(Platform.OS === 'ios'
        ? { keychainAccessible: SecureStore.WHEN_PASSCODE_SET_THIS_DEVICE_ONLY }
        : {}),
    });
  },
};
```

> **iOS Keychain Persistence Gotcha:** iOS Keychain items survive app uninstall/reinstall. Store a non-secret installation sentinel in `AsyncStorage` (cleared on uninstall); on first launch when sentinel is absent, wipe orphaned Keychain keys before bootstrapping session.

---

## 3. Single-Flight Refresh Mutex

Parallel requests hitting `401` simultaneously will trigger **refresh token reuse detection** on rotating refresh tokens and revoke the entire session unless serialized through a single promise.

```ts
// src/shared/auth/session.ts
import { z } from 'zod';
import { env } from '../config/env';
import { tokenStorage } from './tokenStorage';

const RefreshResponseSchema = z.object({
  accessToken: z.string().min(1),
  refreshToken: z.string().min(1),
  expiresIn: z.number().int().positive(),
});

let refreshInFlight: Promise<boolean> | null = null;
type SignOutListener = (reason: 'manual' | 'session_expired') => void;
const listeners = new Set<SignOutListener>();

export function onSignOut(listener: SignOutListener): () => void {
  listeners.add(listener);
  return () => listeners.delete(listener);
}

export async function getAccessToken(): Promise<string | null> {
  return tokenStorage.getAccessToken();
}

export function refreshSessionSingleFlight(): Promise<boolean> {
  if (refreshInFlight) return refreshInFlight;

  refreshInFlight = (async () => {
    try {
      const currentRefresh = await tokenStorage.getRefreshToken();
      if (!currentRefresh) return false;

      const response = await fetch(`${env.API_BASE_URL}/api/v1/auth/refresh`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
        body: JSON.stringify({ refreshToken: currentRefresh }),
      });

      if (!response.ok) {
        // Distinguish transient server/network failures from explicit invalid/revoked token
        if (response.status === 401 || response.status === 403) return false;
        throw new Error(`Transient refresh failure: ${response.status}`);
      }

      const parsed = RefreshResponseSchema.parse(await response.json());
      tokenStorage.setAccessToken(parsed.accessToken);
      await tokenStorage.setRefreshToken(parsed.refreshToken);
      return true;
    } catch {
      // Do NOT clear session on offline/5xx; caller handles offline UX gracefully
      return false;
    } finally {
      refreshInFlight = null;
    }
  })();

  return refreshInFlight;
}

export async function clearSessionAndNotify(reason: 'manual' | 'session_expired'): Promise<void> {
  await tokenStorage.clearAll();
  for (const listener of listeners) listener(reason);
}
```

> **Production refinement:** Differentiate `refreshed` / `invalid_session` / `transient_error` as a discriminated union (`'ok' | 'revoked' | 'offline'`) so airplane-mode token expiry never logs the user out forcefully.

---

## 4. OAuth 2.1 / OIDC with PKCE Flow

1. Generate cryptographically random `code_verifier` (43–128 chars) and `state` nonce using `expo-crypto` (`getRandomBytesAsync`).
2. Derive `code_challenge = BASE64URL(SHA256(code_verifier))` with `code_challenge_method = S256`.
3. Open authorization URL via `expo-auth-session` / `react-native-app-auth` using Universal Links / App Links redirect URI (`https://app.example.com/auth/callback`) where possible over custom URL schemes (prevents scheme hijacking).
4. Strictly verify returned `state` equals stored nonce before exchanging code.
5. Exchange `authorization_code` + `code_verifier` over TLS to backend BFF or IdP token endpoint.
6. Verify backend handles token rotation, session list management, and device revocation.

---

## 5. Biometric Step-Up & App-Background Privacy

- **High-risk actions** (wire transfers, role changes, exporting PII, API key creation) require **server-verified step-up authentication** (fresh OTP/passkey/re-auth token), not solely client-side Face ID.
- **App Switcher Snapshot Redaction:** On `AppState === 'inactive' | 'background'`, overlay a privacy screen (blur/brand cover) on financial, medical, or enterprise apps so OS task-switcher screenshots do not leak account balances or PII.
- **Inactivity Timeout:** Track last foreground interaction timestamp for regulated apps (banking/ERP/health); lock UI behind biometric/PIN gate after policy threshold (e.g., 5 min).

---

## 6. Atomic Sign-Out & Account Switching Sequence

1. Call backend `POST /api/v1/auth/logout` with current `refreshToken` and `devicePushToken` (best-effort with short 3s timeout; never block local wipe on offline state).
2. `await tokenStorage.clearAll()`.
3. `queryClient.clear()` (in-memory + persisted disk cache).
4. Clear user-scoped MMKV instance (`userStorage.clearAll()`) and offline mutation queue **unless** unsynced data requires explicit confirmation dialog before sign-out.
5. Reset analytics user identity (`analytics.reset()`).
6. Transition navigation stack to unauthenticated root via declarative auth gate (never `navigation.navigate('Login')` leaving authenticated history in back stack).

---

## 7. Verification Checklist

- [ ] Kill app mid-session → relaunch → silent refresh succeeds without login flash.
- [ ] Trigger 5 concurrent requests with expired access token → exactly **1** refresh request fires.
- [ ] Toggle Airplane Mode with expired access token → user sees offline banner, **not** logged out.
- [ ] Uninstall & reinstall on iOS → orphaned Keychain token purged on first launch.
- [ ] Inspect Android backup config (`android:allowBackup="false"` or explicit exclusion rules) so tokens cannot leak via cloud backup.
- [ ] Verify biometric enrollment change invalidates biometric-bound key (`WHEN_PASSCODE_SET_THIS_DEVICE_ONLY` / KeyStore `setInvalidatedByBiometricEnrollment(true)`).
