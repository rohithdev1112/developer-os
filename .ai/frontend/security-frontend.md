# Frontend Security Standards

> **Scope:** Defense-in-depth client security covering Content Security Policy (CSP), XSS prevention, safe URLs/links, DOM sanitization, clickjacking, third-party scripts, dependency hygiene, and browser privacy.  
> **Companion:** [auth-client.md](./auth-client.md), [nextjs-standards.md](./nextjs-standards.md), [../memory/forbidden-patterns.md](../memory/forbidden-patterns.md).

---

## 1. Content Security Policy (CSP) & Security Headers

Generate a **per-request cryptographic nonce** in `middleware.ts` and attach strict CSP + browser hardening headers on HTML responses:

| Header | Baseline Production Value |
|---|---|
| `Content-Security-Policy` | `default-src 'self'; script-src 'self' 'nonce-{NONCE}' 'strict-dynamic'; style-src 'self' 'nonce-{NONCE}'; img-src 'self' data: blob: https:; font-src 'self'; connect-src 'self' https://<api-origin>; frame-ancestors 'none'; base-uri 'self'; form-action 'self'; object-src 'none'; upgrade-insecure-requests;` |
| `Strict-Transport-Security` | `max-age=63072000; includeSubDomains; preload` |
| `X-Content-Type-Options` | `nosniff` |
| `Referrer-Policy` | `strict-origin-when-cross-origin` |
| `Permissions-Policy` | `camera=(), microphone=(), geolocation=(), payment=(), usb=()` (allowlist explicitly only what the app uses) |
| `Cross-Origin-Opener-Policy` | `same-origin` (verify compatibility with OAuth popups if used) |

- **Avoid `'unsafe-eval'` and `'unsafe-inline'` in `script-src` in production.** Roll out new strict policies via `Content-Security-Policy-Report-Only` first to eliminate breakage before enforcing.
- Note: if Tailwind runtime or third-party style injection blocks nonce-based `style-src`, narrow `'unsafe-inline'` strictly to `style-src` while keeping `script-src` strictly nonce-protected.
- Prefer `frame-ancestors 'none'` (or explicit allowlist) over legacy `X-Frame-Options` (include `X-Frame-Options: DENY` for legacy compatibility if required).

---

## 2. XSS & Safe Rendering Rules

1. **Rely on React JSX auto-escaping by default.** Never bypass it.
2. **`dangerouslySetInnerHTML`, `innerHTML`, `outerHTML`, `document.write`, `eval`, `new Function`, and `setTimeout("string")` are FORBIDDEN.**
3. **If rendering trusted rich HTML/Markdown is unavoidable** (e.g., CMS body):
   - Render Markdown to React nodes safely via `react-markdown` **without** `rehype-raw`, **OR**
   - Sanitize strictly with `DOMPurify.sanitize(html, { ALLOWED_TAGS: [...], ALLOWED_ATTR: [...], ALLOW_DATA_ATTR: false })` immediately before insertion—never store sanitized HTML hoping it stays clean, sanitize at the render sink.
   - Add automated unit tests verifying `<script>`, `<img onerror=...>`, `<svg onload=...>`, and `javascript:` URIs are stripped.
4. **Never interpolate untrusted data into `<style>`, SVG strings, or JSON-LD `<script>` tags** (for JSON-LD, escape `<` as `\u003c`; see [seo.md](./seo.md)).
5. **Prevent prototype pollution:** never merge untrusted JSON via recursive object merge onto plain objects without rejecting `__proto__`, `constructor`, and `prototype`; use `Map` for arbitrary string-keyed lookups.

---

## 3. Safe URLs, External Links & Open Redirects

User- or API-supplied URLs (`href`, `src`, `window.open`, `router.push`) are XSS and phishing vectors (`javascript:`, `data:`, `vbscript:`):

```ts
// src/lib/security/safe-url.ts
const ALLOWED_PROTOCOLS = new Set(['https:', 'http:', 'mailto:', 'tel:']);

export function sanitizeExternalUrl(raw: string | null | undefined): string | null {
  if (!raw) return null;
  try {
    const url = new URL(raw, 'https://placeholder.invalid');
    if (url.origin === 'https://placeholder.invalid') {
      return raw.startsWith('/') && !raw.startsWith('//') ? raw : null;
    }
    return ALLOWED_PROTOCOLS.has(url.protocol) ? url.href : null;
  } catch {
    return null;
  }
}
```

- **External links opening in a new tab:** always add `rel="noopener noreferrer"` alongside `target="_blank"` (defense-in-depth across browsers and privacy for `Referer`).
- **Reverse tabnabbing & phishing:** display clear domain cues for external redirects when leaving the authenticated workspace.
- **Post-login / callback redirects:** always validate with `sanitizeReturnTo()` (see [auth-client.md](./auth-client.md)).

---

## 4. `postMessage`, Iframes & WebSockets

- **Receiving `postMessage`:** always check `event.origin` against an exact allowlist (never `event.origin.includes('trusted.com')`!) AND validate `event.data` with Zod.
- **Sending `postMessage`:** always specify the exact `targetOrigin`—never `'*'` for sensitive data.
- **Sandboxing iframes:** apply the minimal `sandbox` attribute (`sandbox="allow-scripts"`—never combine `allow-scripts` with `allow-same-origin` on untrusted content).
- **WebSockets:** always use `wss://` in production, validate incoming frames with Zod, authenticate via HttpOnly cookie or short-lived server-issued ticket (never long-lived token in URL query string).

---

## 5. Secrets, Source Maps & Supply-Chain Hygiene

- **Never put secrets, private API keys, webhook secrets, or internal URLs in `NEXT_PUBLIC_*` / `VITE_*` variables.** Everything bundled for the browser is public.
- **Disable public source maps** in production builds unless uploaded strictly to a private error-tracker vault (e.g., Sentry) and stripped from deployed static assets.
- **Third-party scripts (analytics, chat widgets):** load minimally via `next/script` with explicit consent gating where GDPR/ePrivacy applies; verify SRI (`integrity`) hashes for CDN scripts not bundled via pnpm.
- **Audit dependencies continuously:** commit `pnpm-lock.yaml`, run `pnpm audit --audit-level=high` in CI, review lockfile diffs on PRs, and pin/vet install scripts (`ignore-scripts=true` where feasible).
- **Never commit `.env`, `.env.local`, or debug HAR traces.**

---

## 6. Anti-Patterns (Review Rejections)

- Passing unvalidated URLs directly to `<a href={userUrl}>` or `window.open(userUrl)`.
- Disabling CSP or adding `'unsafe-eval'` / wildcard `*` origins to work around a single widget.
- Embedding third-party trackers without consent or passing PII/emails into analytics URL/event payloads.
- Rendering user-supplied SVGs inline (use `<img src>` served with `Content-Type: image/svg+xml` + CSP sandbox or rasterize server-side).
- Trusting `event.origin.endsWith('.example.com')` without full `URL` host parsing (`evilexample.com` bypass).
- Shipping `NEXT_PUBLIC_STRIPE_SECRET_KEY` or any privileged key in client bundles.
