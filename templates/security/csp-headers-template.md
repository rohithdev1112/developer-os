# Content Security Policy (CSP) & Hardened HTTP Headers Template

> **Goal:** Strict nonce-based CSP Level 3 preventing XSS, clickjacking, MIME sniffing, data exfiltration, and downgrade attacks.  
> **Rollout:** Start in `Content-Security-Policy-Report-Only`, verify zero legitimate violations, then enforce.

---

## 1. Standard Baseline Headers

| Header | Recommended Value | Purpose |
|---|---|---|
| `Strict-Transport-Security` | `max-age=31536000; includeSubDomains; preload` | Force HTTPS (after verifying all subdomains support TLS) |
| `X-Content-Type-Options` | `nosniff` | Prevent MIME-type confusion |
| `X-Frame-Options` | `DENY` | Legacy clickjacking defense (paired with `frame-ancestors 'none'`) |
| `Referrer-Policy` | `strict-origin-when-cross-origin` (or `no-referrer` for APIs) | Prevent leaking sensitive query paths |
| `Permissions-Policy` | `camera=(), microphone=(), geolocation=(), payment=(), usb=()` | Disable unused powerful browser features |
| `Cross-Origin-Opener-Policy` | `same-origin` | Isolate browsing context group |
| `Cross-Origin-Resource-Policy` | `same-origin` | Prevent cross-origin side-channel reads |
| `Cache-Control` (API / auth) | `no-store` | Prevent caching private/auth responses on shared proxies |

---

## 2. Strict Nonce-Based CSP (Web Apps / Next.js)

```text
default-src 'self';
script-src 'self' 'nonce-<CRYPTO_RANDOM_BASE64>' 'strict-dynamic';
style-src 'self' 'nonce-<CRYPTO_RANDOM_BASE64>';
img-src 'self' data: https://<cdn.example.com>;
font-src 'self';
connect-src 'self' https://<api.example.com>;
media-src 'self';
object-src 'none';
base-uri 'self';
form-action 'self';
frame-ancestors 'none';
upgrade-insecure-requests;
report-to csp-endpoint;
```

> **Never use** `'unsafe-eval'`, `'unsafe-inline'` in `script-src`, or wildcard `*` in `connect-src` / `script-src`.

---

## 3. Pure JSON API CSP (Express / PHP / Go)

```text
default-src 'none'; frame-ancestors 'none'; base-uri 'none';
```

---

## 4. Next.js `middleware.ts` Nonce Pattern

```ts
import { NextResponse, type NextRequest } from 'next/server';

export function middleware(request: NextRequest): NextResponse {
  const nonce = Buffer.from(crypto.randomUUID()).toString('base64');
  const csp = [
    "default-src 'self'",
    `script-src 'self' 'nonce-${nonce}' 'strict-dynamic'`,
    `style-src 'self' 'nonce-${nonce}'`,
    "img-src 'self' data: https:",
    "font-src 'self'",
    "connect-src 'self' https://<api.example.com>",
    "object-src 'none'",
    "base-uri 'self'",
    "form-action 'self'",
    "frame-ancestors 'none'",
    'upgrade-insecure-requests',
  ].join('; ');

  const requestHeaders = new Headers(request.headers);
  requestHeaders.set('x-nonce', nonce);
  requestHeaders.set('Content-Security-Policy', csp);

  const response = NextResponse.next({ request: { headers: requestHeaders } });
  response.headers.set('Content-Security-Policy', csp);
  response.headers.set('X-Content-Type-Options', 'nosniff');
  response.headers.set('Referrer-Policy', 'strict-origin-when-cross-origin');
  response.headers.set('X-Frame-Options', 'DENY');
  return response;
}
```

---

## 5. Nginx Reverse Proxy Snippet

```nginx
server_tokens off;
add_header Strict-Transport-Security "max-age=31536000; includeSubDomains; preload" always;
add_header X-Content-Type-Options "nosniff" always;
add_header X-Frame-Options "DENY" always;
add_header Referrer-Policy "strict-origin-when-cross-origin" always;
add_header Permissions-Policy "camera=(), microphone=(), geolocation=(), payment=(), usb=()" always;
add_header Cross-Origin-Opener-Policy "same-origin" always;
add_header Cross-Origin-Resource-Policy "same-origin" always;
```

> **Verification:** Test live responses with `curl -sI https://<app.example.com>` and confirm zero `unsafe-inline` / `unsafe-eval` warnings in DevTools Security & Lighthouse.
