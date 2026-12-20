# Client-Side Auth & Session Architecture

> **Scope:** Secure browser authentication patterns, cookie-based sessions, CSRF protection, OAuth/OIDC PKCE, MFA/passkeys, tenant switching, token storage prohibitions, and client-side RBAC UX guards.  
> **Companion:** [security-frontend.md](./security-frontend.md), [nextjs-standards.md](./nextjs-standards.md), [caching-data-fetching.md](./caching-data-fetching.md), [../memory/forbidden-patterns.md](../memory/forbidden-patterns.md).

---

## 1. Session Storage Standard (Zero Tolerance)

| Storage Mechanism | Verdict | Rationale |
|---|---|---|
| **`HttpOnly; Secure; SameSite=Lax` (or `Strict`) Cookie** | **Required** | Inaccessible to JavaScript (`document.cookie`), mitigates XSS token theft |
| In-memory JS variable (short-lived access token only, optional BFF) | Acceptable only if backed by HttpOnly rotating refresh cookie | Lost on reload; prefer pure BFF cookie session |
| `localStorage` | **FORBIDDEN** | Persistent XSS exfiltration, cross-tab/extension readable |
| `sessionStorage` | **FORBIDDEN** | XSS exfiltration |
| URL query parameter / hash fragment | **FORBIDDEN** | Leaks in history, logs, analytics, `Referer` headers |

Prefer the **Backend-for-Frontend (BFF)** pattern in Next.js: the browser only ever holds an opaque, signed/encrypted `HttpOnly` session cookie (with `__Host-` prefix on HTTPS: `Path=/`, `Secure`, `HttpOnly`, no `Domain` attribute). Upstream OAuth access/refresh tokens stay strictly server-side.

---

## 2. Authentication UX vs. Authorization Security

- **Client-side role/permission checks are strictly UX** (hiding/disabling irrelevant buttons, tailoring navigation). They provide **zero security**.
- **Every** Server Component data read, DAL query, Server Action, and API route must independently enforce session validity, RBAC/ABAC permissions, `tenantId` scope, and object ownership.
- Treat `middleware.ts` cookie checks as **optimistic routing redirects only**—never skip full cryptographic/DB session verification inside the DAL.

---

## 3. OAuth / OIDC, MFA & Passkey Flows

- **OAuth / OIDC:** Always use **Authorization Code flow with PKCE (`S256`)** and a cryptographically random `state` + `nonce` stored server-side. Never use Implicit Flow (`response_type=token`).
- **Safe Redirect (`returnTo` / `next`):** validate every post-login redirect target strictly as a relative same-origin path (reject `//evil.com`, `https://...`, `javascript:`, backslashes `\/evil.com`). Fall back to `/`.
- **MFA & Passkeys:** support WebAuthn / passkeys and TOTP (`autoComplete="one-time-code"`), allow password-manager paste, and never reveal whether an email/username exists on login or password-reset responses (prevent account enumeration).
- **Step-up re-authentication:** require recent auth (or MFA prompt) for high-risk mutations: password/email change, API key issuance, billing bank-account change, tenant deletion, or role elevation.

---

## 4. CSRF Protection

- Set `SameSite=Lax` (minimum) or `SameSite=Strict` on session cookies.
- Verify `Origin` (falling back to `Referer` host match) against an explicit allowlist on all state-changing `POST`/`PUT`/`PATCH`/`DELETE` endpoints (Next.js Server Actions include built-in Origin/Host checks—do **not** weaken `allowedOrigins` with wildcards).
- For cross-site or legacy browser environments, add a synchronizer CSRF token (or double-submit signed token tied to the session).
- Never mutate state via `GET` requests (e.g., `/logout` must be `POST`, never a prefetched `<Link href="/logout">`).

---

## 5. Multi-Tenant Switching & Sign-Out Cleanup

When a user **signs out** OR **switches active tenant/organization**:

1. Execute a `POST` request to invalidate the session (or rotate active tenant scope server-side with membership verification).
2. Unconditionally purge all client caches and stores:
   - `queryClient.clear()` (TanStack Query)
   - Reset all user/tenant-scoped Zustand stores
   - Clear any non-essential session draft keys
3. Perform a hard navigation (`window.location.assign('/login')` or router refresh + explicit boundary reset) so RSC flight cache and in-memory state from Tenant A cannot linger for Tenant B.
4. Guard cross-tab sign-out via `BroadcastChannel('auth')` (sending only `{ type: 'SIGNED_OUT' }`, never tokens or PII) so sibling tabs immediately purge sensitive state.

---

## 6. Safe Redirect Validator

```ts
// src/lib/security/safe-redirect.ts
export function sanitizeReturnTo(raw: string | null | undefined, fallback = '/'): string {
  if (!raw || typeof raw !== 'string') return fallback;
  const trimmed = raw.trim();
  // Must start with a single '/' and never '//' or backslash (protocol-relative / parser quirks)
  if (!trimmed.startsWith('/') || trimmed.startsWith('//') || trimmed.includes('\\')) {
    return fallback;
  }
  try {
    const parsed = new URL(trimmed, 'http://localhost');
    if (parsed.origin !== 'http://localhost') return fallback;
    return `${parsed.pathname}${parsed.search}${parsed.hash}`;
  } catch {
    return fallback;
  }
}
```

---

## 7. Anti-Patterns (Review Rejections)

- Reading/writing JWTs in `localStorage`, `sessionStorage`, or non-HttpOnly cookies.
- Passing sensitive auth tokens through `NEXT_PUBLIC_*` env vars or React Context props serialized into RSC HTML.
- Redirecting directly to unvalidated `searchParams.get('next')` / `returnTo` (open redirect).
- Logging users out via `<a href="/api/auth/logout">` `GET` route (prefetch/CSRF logout).
- Keeping Tenant A's TanStack Query cache or Zustand state alive after switching to Tenant B.
- Showing `"Email already exists"` vs `"Password incorrect"` differently on login (user enumeration).
- Treating hidden UI buttons as authorization enforcement.
