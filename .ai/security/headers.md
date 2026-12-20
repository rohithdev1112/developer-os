# HTTP Security Headers & CORS Specification

> **Standards:** OWASP ASVS v4.0.3 V14.4 (Level 2), OWASP Secure Headers Project, CSP Level 3, Fetch Standard.

---

## 1. Mandatory Baseline Headers (All HTML Responses)

```http
Strict-Transport-Security: max-age=63072000; includeSubDomains; preload
Content-Security-Policy: default-src 'self'; script-src 'self' 'nonce-<CRYPTO_NONCE>' 'strict-dynamic'; style-src 'self' 'nonce-<CRYPTO_NONCE>'; img-src 'self' data: blob: https://cdn.example.com; font-src 'self'; connect-src 'self' https://api.example.com; frame-ancestors 'none'; base-uri 'none'; form-action 'self'; object-src 'none'; upgrade-insecure-requests
X-Content-Type-Options: nosniff
X-Frame-Options: DENY
Referrer-Policy: strict-origin-when-cross-origin
Permissions-Policy: camera=(), microphone=(), geolocation=(), payment=(), usb=(), interest-cohort=(), browsing-topics=()
Cross-Origin-Opener-Policy: same-origin
Cross-Origin-Resource-Policy: same-origin
Cross-Origin-Embedder-Policy: require-corp
```

> **Note on `COEP: require-corp`:** Enable where third-party embeds/images send `CORP`/`CORS` headers; otherwise use `credentialless` or document the specific exception.  
> **Note on `style-src`:** Avoid `'unsafe-inline'` in production; if a UI library strictly injects inline styles, prefer nonces or scoped hashes and document the tradeoff.

### Mandatory Headers for JSON API Responses
```http
Strict-Transport-Security: max-age=63072000; includeSubDomains; preload
Content-Security-Policy: default-src 'none'; frame-ancestors 'none'
X-Content-Type-Options: nosniff
Referrer-Policy: no-referrer
Cache-Control: no-store
Cross-Origin-Resource-Policy: same-site
```

### Headers to Strip (Information Disclosure)
- Remove `X-Powered-By` (Express/PHP/Next.js `poweredByHeader: false`).
- Minimize/strip `Server` version banner at reverse proxy (Nginx `server_tokens off;`).
- Strip internal headers (`X-AspNet-Version`, debug trace headers) before client egress.

---

## 2. Hardened CORS Policy

```ts
// VULNERABLE: Reflects any Origin alongside credentials — gives every website full API read access!
res.setHeader('Access-Control-Allow-Origin', req.headers.origin ?? '*');
res.setHeader('Access-Control-Allow-Credentials', 'true');

// HARDENED: Exact origin allowlist + Vary: Origin + explicit methods & headers
const ALLOWED_ORIGINS = new Set([
  'https://app.example.com',
  'https://admin.example.com',
]);

export function strictCorsMiddleware(req: Request, res: Response, next: NextFunction): void {
  const origin = req.get('origin');
  res.vary('Origin'); // Mandatory so CDNs/proxies never serve wrong CORS header

  if (origin && ALLOWED_ORIGINS.has(origin)) {
    res.setHeader('Access-Control-Allow-Origin', origin);
    res.setHeader('Access-Control-Allow-Credentials', 'true');
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, PATCH, DELETE, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization, X-CSRF-Token, Idempotency-Key');
    res.setHeader('Access-Control-Max-Age', '600');
  }

  if (req.method === 'OPTIONS') {
    res.status(origin && ALLOWED_ORIGINS.has(origin) ? 204 : 403).end();
    return;
  }
  next();
}
```

### CORS Forbidden Patterns
- `Access-Control-Allow-Origin: *` paired with `Access-Control-Allow-Credentials: true`.
- Regex substring matching (`origin.includes('example.com')` — bypassed by `https://example.com.evil.com`).
- Allowing `Origin: null` (triggered by sandboxed iframes and `file://`).

---

## 3. Framework Implementation Examples

### Next.js (`middleware.ts` — Per-Request Nonce CSP)
```ts
import { NextResponse, type NextRequest } from 'next/server';

export function middleware(request: NextRequest) {
  const nonce = Buffer.from(crypto.randomUUID()).toString('base64');
  const csp = [
    "default-src 'self'",
    `script-src 'self' 'nonce-${nonce}' 'strict-dynamic'`,
    `style-src 'self' 'nonce-${nonce}'`,
    "img-src 'self' data: blob:",
    "font-src 'self'",
    "object-src 'none'",
    "base-uri 'none'",
    "form-action 'self'",
    "frame-ancestors 'none'",
    'upgrade-insecure-requests',
  ].join('; ');

  const requestHeaders = new Headers(request.headers);
  requestHeaders.set('x-nonce', nonce);
  requestHeaders.set('Content-Security-Policy', csp);

  const response = NextResponse.next({ request: { headers: requestHeaders } });
  response.headers.set('Content-Security-Policy', csp);
  response.headers.set('Strict-Transport-Security', 'max-age=63072000; includeSubDomains; preload');
  response.headers.set('X-Content-Type-Options', 'nosniff');
  response.headers.set('X-Frame-Options', 'DENY');
  response.headers.set('Referrer-Policy', 'strict-origin-when-cross-origin');
  response.headers.set('Permissions-Policy', 'camera=(), microphone=(), geolocation=(), payment=()');
  return response;
}
```

### Nginx Edge Config
```nginx
server_tokens off;
add_header Strict-Transport-Security "max-age=63072000; includeSubDomains; preload" always;
add_header X-Content-Type-Options "nosniff" always;
add_header X-Frame-Options "DENY" always;
add_header Referrer-Policy "strict-origin-when-cross-origin" always;
```

### Password-Reset / Magic-Link Page Override
Set `Referrer-Policy: no-referrer` explicitly on any page carrying sensitive tokens in its URL fragment or query string.

---

## 4. Negative Test Cases

- [ ] `curl -I -H "Origin: https://evil.example.com" https://api.example.com/v1/me` omits `Access-Control-Allow-Origin`.
- [ ] `Origin: https://example.com.attacker.test` and `Origin: null` receive no CORS grant and `403` on preflight.
- [ ] Response headers contain HSTS, CSP (no `'unsafe-eval'`), `nosniff`, `DENY`, and no `X-Powered-By`.
- [ ] Authenticated API responses contain `Cache-Control: no-store`.
- [ ] Embedding app inside `<iframe src="https://app.example.com">` from another origin is blocked by `frame-ancestors 'none'`.

---

## 5. Audit Verification Items

- [ ] Headers tested via automated integration test in CI against production-mode build.
- [ ] CSP deployed in `Content-Security-Policy-Report-Only` first during migrations, then promoted to enforced mode with zero violations.
- [ ] `Vary: Origin` present on every CORS-enabled response.
