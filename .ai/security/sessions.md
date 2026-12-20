# Session Management Specification

> **Standards:** OWASP ASVS v4.0.3 V3 (Level 2), RFC 6265bis (Cookies & `__Host-` prefix).  
> **Default:** Opaque, server-side, CSPRNG session tokens stored hashed in Redis/PostgreSQL are the recommended choice for web applications and BFFs.

---

## 1. Threat Vectors

- **Session fixation:** Attacker sets or predicts victim's session ID before login and reuses it after victim authenticates.
- **Session hijacking (XSS / MITM):** Missing `HttpOnly` or `Secure` allows script or plaintext interception.
- **Predictable session IDs:** Sequential IDs, timestamps, or `Math.random()` values allow brute-force takeover.
- **Incomplete logout / revocation:** Client clears cookie while server-side session stays valid.
- **Session stuffing in URLs:** `?sessionId=...` leaks via `Referer`, proxy logs, and browser history.
- **Infinite session lifetime:** Unattended or stolen laptop stays authenticated indefinitely.

---

## 2. Mandatory Cookie Configuration

```http
Set-Cookie: __Host-sid=<opaque_256bit_base64url>; Path=/; HttpOnly; Secure; SameSite=Lax
```

| Attribute | Value | Why |
|---|---|---|
| Name prefix | `__Host-` | Browser guarantees `Secure`, `Path=/`, and **no `Domain`** attribute (blocks subdomain cookie tossing) |
| Entropy | **256 bits** (`crypto.randomBytes(32)`) | Far exceeds ASVS 128-bit floor |
| `HttpOnly` | Required | Blocks `document.cookie` access during XSS |
| `Secure` | Required | HTTPS-only transmission (exception: `localhost` dev only) |
| `SameSite` | `Lax` default; `Strict` for admin/banking | Mitigates cross-site CSRF on state-changing requests |
| `Path` | `/` | Required by `__Host-` prefix |
| `Domain` | **Omitted** | Prevents sibling subdomains from reading/overwriting cookies |
| DB storage | Store **`SHA-256(token)`** only | DB read dump cannot hijack active sessions |

---

## 3. Session Lifecycle & Timeout Policy

| Role / Sensitivity | Idle Timeout | Absolute Timeout | Max Concurrent Sessions |
|---|---|---|---|
| Standard SaaS user | 24 hours | 30 days | Configurable (default 10) |
| Privileged / Admin / Billing | 15–30 minutes | 8–12 hours | 3 (alert on new device) |
| Pre-auth MFA challenge | 5 minutes | 5 minutes | 1 (single-use) |

### Mandatory Rotation & Invalidation Events
- **Rotate (mint brand-new ID, delete old row)** on: login, MFA step-up, OAuth callback, role/privilege change, impersonation start/stop.
- **Invalidate ALL user sessions** on: password change, password reset, email change, MFA disabled, account suspension, or detected session anomaly.
- **Invalidate current session server-side** on logout (and clear cookie with matching attributes + `Max-Age=0`).

---

## 4. Hardened Implementation (TypeScript / Node.js)

```ts
import { createHash, randomBytes } from 'node:crypto';
import type { Response } from 'express';

export const SESSION_COOKIE_NAME = '__Host-sid';

export interface SessionRecord {
  idHash: string;
  userId: string;
  tenantId: string;
  amr: string[];
  authTime: Date;
  createdAt: Date;
  lastActiveAt: Date;
  expiresAt: Date;
  absoluteExpiresAt: Date;
  ipPrefix: string; // e.g., /24 IPv4 or /48 IPv6 — avoids false drops on mobile roaming
  userAgentHash: string;
}

function hashSessionToken(rawToken: string): string {
  return createHash('sha256').update(rawToken, 'utf8').digest('hex');
}

export async function createSession(
  res: Response,
  params: { userId: string; tenantId: string; amr: string[]; isPrivileged: boolean; ipPrefix: string; ua: string },
): Promise<void> {
  const rawToken = randomBytes(32).toString('base64url'); // 256-bit CSPRNG
  const idHash = hashSessionToken(rawToken);
  const now = new Date();
  const idleMs = params.isPrivileged ? 30 * 60_000 : 24 * 60 * 60_000;
  const absMs = params.isPrivileged ? 12 * 60 * 60_000 : 30 * 24 * 60 * 60_000;

  await db.session.create({
    data: {
      idHash,
      userId: params.userId,
      tenantId: params.tenantId,
      amr: params.amr,
      authTime: now,
      createdAt: now,
      lastActiveAt: now,
      expiresAt: new Date(now.getTime() + idleMs),
      absoluteExpiresAt: new Date(now.getTime() + absMs),
      ipPrefix: params.ipPrefix,
      userAgentHash: createHash('sha256').update(params.ua).digest('hex'),
    },
  });

  res.cookie(SESSION_COOKIE_NAME, rawToken, {
    httpOnly: true,
    secure: true,
    sameSite: params.isPrivileged ? 'strict' : 'lax',
    path: '/',
    maxAge: absMs,
  });
}

export async function rotateSessionOnPrivilegeChange(
  oldRawToken: string,
  res: Response,
  params: Parameters<typeof createSession>[1],
): Promise<void> {
  await db.session.deleteMany({ where: { idHash: hashSessionToken(oldRawToken) } });
  await createSession(res, params);
}

export async function destroySession(rawToken: string, res: Response): Promise<void> {
  await db.session.deleteMany({ where: { idHash: hashSessionToken(rawToken) } });
  res.clearCookie(SESSION_COOKIE_NAME, { httpOnly: true, secure: true, sameSite: 'lax', path: '/' });
}
```

### PHP 8.3 / Laravel Configuration (`config/session.php`)
```php
<?php
declare(strict_types=1);

return [
    'driver' => 'redis',
    'lifetime' => 30, // minutes idle for privileged portals
    'expire_on_close' => false,
    'encrypt' => true,
    'cookie' => '__Host-session',
    'path' => '/',
    'domain' => null, // Must be null for __Host- prefix
    'secure' => true,
    'http_only' => true,
    'same_site' => 'lax',
];
```
Always call `$request->session()->regenerate();` after login and `$request->session()->invalidate(); $request->session()->regenerateToken();` on logout.

---

## 5. Admin Impersonation Safety

- Never overwrite the admin's original session silently.
- Store `impersonatorId` inside the impersonation session, display a persistent banner in UI, limit TTL to **30 minutes**, forbid sensitive actions (password/MFA/API-key/billing bank edits), and log **every** action under both `actorId = impersonatorId` and `effectiveUserId`.

---

## 6. Negative Test Cases

- [ ] Pre-login cookie sent during login is deleted and replaced with a different cookie value (fixation test).
- [ ] Replaying the old session cookie after logout returns `401` (server-side invalidation test).
- [ ] Request after idle timeout expires returns `401` even if `maxAge` cookie has not expired in browser.
- [ ] Request after absolute timeout expires returns `401` even with continuous activity.
- [ ] Inspecting DB/Redis shows only SHA-256 hashes — raw cookie string does not appear anywhere in storage.
- [ ] Passing `?session=<id>` in query string is ignored by session middleware.

---

## 7. Audit Verification Items

- [ ] Cookie uses `__Host-` prefix, `HttpOnly`, `Secure`, `SameSite=Lax/Strict`, and no `Domain`.
- [ ] Session ID rotated on login, MFA elevation, and role changes.
- [ ] Password change/reset revokes all active sessions for the user.
- [ ] Authenticated responses include `Cache-Control: no-store`.
- [ ] Users have a "Devices & Active Sessions" page to revoke sessions manually.
