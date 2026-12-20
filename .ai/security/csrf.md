# Cross-Site Request Forgery (CSRF) Specification

> **Standards:** OWASP ASVS v4.0.3 V4.2.2 (Level 2), OWASP CSRF Prevention Cheat Sheet, W3C Fetch Metadata.  
> **Scope:** Every state-changing endpoint (`POST`, `PUT`, `PATCH`, `DELETE`) authenticated via browser cookies.

---

## 1. Threat Vectors

- Malicious third-party page submits a hidden `<form>` or `fetch(..., { credentials: 'include' })` causing the victim's browser to automatically attach session cookies.
- Subdomain takeover on `blog.example.com` bypasses `SameSite=Lax/Strict` because cookies are *same-site* (eTLD+1) even across subdomains.
- State-changing `GET` endpoint triggered via `<img src="https://app.example.com/logout?all=1">`.
- `Content-Type: text/plain` or `application/x-www-form-urlencoded` simple requests bypass CORS preflight!
- Login CSRF: Attacker logs victim into attacker's account to capture victim's saved actions/payment card.

---

## 2. Layered Defense-in-Depth Architecture

Never rely on a single CSRF control. Combine all four layers:

1. **No state changes on `GET`/`HEAD`/`OPTIONS`.** Always use `POST`/`PUT`/`PATCH`/`DELETE`.
2. **Cookies:** `__Host-` prefix + `SameSite=Lax` (or `Strict` for admin/billing) + `Secure` + `HttpOnly`.
3. **Fetch Metadata + `Origin`/`Referer` verification:** Reject cross-site mutating requests immediately before routing.
4. **Synchronizer Token (or HMAC Double-Submit Token):** Cryptographic per-session CSRF token validated with `timingSafeEqual` on cookie-authenticated mutations.

**Note:** Pure `Authorization: Bearer <token>` APIs (where cookies are **never** accepted for auth) are inherently immune to browser CSRF — **provided** you never fall back to reading auth from cookies on those routes.

---

## 3. Hardened Middleware (TypeScript / Express)

```ts
import { timingSafeEqual, createHmac, randomBytes } from 'node:crypto';
import type { Request, Response, NextFunction } from 'express';

const SAFE_METHODS = new Set(['GET', 'HEAD', 'OPTIONS']);
const ALLOWED_ORIGINS = new Set(
  (process.env.ALLOWED_ORIGINS ?? '').split(',').map((o) => o.trim()).filter(Boolean),
);

export function csrfOriginGuard(req: Request, res: Response, next: NextFunction): void {
  if (SAFE_METHODS.has(req.method)) return next();

  // Layer 1: W3C Fetch Metadata check (modern browsers)
  const fetchSite = req.get('sec-fetch-site');
  if (fetchSite && fetchSite !== 'same-origin' && fetchSite !== 'none') {
    res.status(403).type('application/problem+json').json({
      type: 'https://errors.example.com/csrf-rejected',
      title: 'Forbidden',
      status: 403,
      detail: 'Cross-site state-changing request rejected.',
    });
    return;
  }

  // Layer 2: Exact Origin (or Referer origin) allowlist
  const origin = req.get('origin');
  const referer = req.get('referer');
  let sourceOrigin: string | null = null;

  if (origin) {
    sourceOrigin = origin;
  } else if (referer) {
    try {
      sourceOrigin = new URL(referer).origin;
    } catch {
      sourceOrigin = null;
    }
  }

  if (!sourceOrigin || !ALLOWED_ORIGINS.has(sourceOrigin)) {
    res.status(403).type('application/problem+json').json({
      type: 'https://errors.example.com/csrf-origin-invalid',
      title: 'Forbidden',
      status: 403,
      detail: 'Request origin is missing or not allowed.',
    });
    return;
  }

  next();
}

// Layer 3: Session-bound HMAC CSRF token (immune to subdomain cookie tossing)
export function issueCsrfToken(sessionIdHash: string, serverSecret: string): string {
  const nonce = randomBytes(16).toString('base64url');
  const message = `${sessionIdHash}.${nonce}`;
  const mac = createHmac('sha256', serverSecret).update(message).digest('base64url');
  return `${nonce}.${mac}`;
}

export function verifyCsrfToken(token: string, sessionIdHash: string, serverSecret: string): boolean {
  const parts = token.split('.');
  if (parts.length !== 2) return false;
  const [nonce, providedMac] = parts;
  if (!nonce || !providedMac) return false;

  const expectedMac = createHmac('sha256', serverSecret)
    .update(`${sessionIdHash}.${nonce}`)
    .digest('base64url');

  const a = Buffer.from(providedMac, 'utf8');
  const b = Buffer.from(expectedMac, 'utf8');
  return a.length === b.length && timingSafeEqual(a, b);
}
```

### Next.js App Router / Server Actions
- Next.js Server Actions compare `Origin` vs `Host` automatically, **but** behind reverse proxies ensure `X-Forwarded-Host` is strictly overwritten by the edge proxy and `serverActions.allowedOrigins` contains only trusted exact hosts (no wildcards).
- Route Handlers (`/api/*`) do **NOT** get automatic CSRF checks — apply `csrfOriginGuard` + CSRF token verification explicitly.

### PHP / Laravel
- Keep `VerifyCsrfToken` / `ValidateCsrfToken` enabled globally on all `web` routes.
- Never put broad wildcards (`api/*`, `admin/*`) in `$except`; only exclude strictly verified HMAC webhook endpoints.

---

## 4. CORS Interaction Rules

- **Never** rely on CORS alone as CSRF protection (simple form POSTs and `text/plain` requests send without preflight).
- Requiring a custom header (`X-CSRF-Token`) forces a CORS preflight on cross-origin JavaScript requests, providing an extra barrier when paired with strict `ALLOWED_ORIGINS`.
- Require `Content-Type: application/json` on JSON API endpoints (rejects `<form enctype="text/plain">` attacks).

---

## 5. Negative Test Cases

- [ ] `POST` with valid session cookie and `Origin: https://evil.example.com` → `403`.
- [ ] `POST` with valid session cookie and `Sec-Fetch-Site: cross-site` → `403`.
- [ ] `POST` with valid session cookie and missing/empty `X-CSRF-Token` → `403`.
- [ ] `POST` with CSRF token minted for Session A replayed on Session B → `403`.
- [ ] `POST` login endpoint with forged cross-site form (Login CSRF) → `403`.
- [ ] `POST` to JSON endpoint using `Content-Type: application/x-www-form-urlencoded` → `415`.

---

## 6. Audit Verification Items

- [ ] Zero `GET` routes create, update, or delete state (including logout and email unsubscribe one-clicks use POST where interactive or signed scoped tokens).
- [ ] All cookie-authenticated mutations protected by `SameSite`, `Origin`/`Sec-Fetch-Site`, and session-bound CSRF token.
- [ ] `ALLOWED_ORIGINS` contains exact canonical HTTPS origins (zero wildcards, zero `http://` in prod).
