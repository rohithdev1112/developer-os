# Cross-Site Scripting (XSS) Prevention Specification

> **Standards:** OWASP ASVS v4.0.3 V5.2 & V5.3 (Level 2), CSP Level 3, Trusted Types.  
> **Scope:** React, Next.js, vanilla TypeScript/DOM, PHP/Blade templates, SVG/Markdown rendering, and email HTML.

---

## 1. Threat Vectors

- **Stored XSS:** Attacker saves malicious HTML/SVG/JS in profile bio, CRM notes, ticket comments, or filenames rendered to admins.
- **Reflected XSS:** Untrusted query parameter echoed unescaped in search results or error pages.
- **DOM-based XSS:** Client code passes `location.search`, `location.hash`, or `postMessage` data into `innerHTML`, `eval`, or `href="javascript:..."`.
- **Protocol injection:** `<a href={userUrl}>` with `javascript:alert(1)` or `data:text/html,...`.
- **SVG XSS:** Uploaded or inline SVGs containing `<script>`, `<foreignObject>`, or `onload=` handlers.
- **Template / JSON-LD injection:** Embedding `JSON.stringify(data)` inside `<script>` tag where `</script>` closes the tag early.

---

## 2. Core Controls

1. **Auto-escaping by default:** Use React JSX (`{value}`), Blade `{{ $value }}`, Twig `{{ value }}`. Never bypass escaping unless data is explicitly sanitized for that exact HTML context.
2. **Sanitize untrusted rich HTML with DOMPurify** using a tight tag/attribute allowlist (and `FORBID_TAGS: ['script', 'style', 'iframe', 'object', 'embed', 'svg', 'math']` unless explicitly required).
3. **Validate URLs** before assigning to `href`, `src`, `action`, or `window.location`: allow **only** `https:`, `http:`, `mailto:` (or relative `/` paths). Reject `javascript:`, `vbscript:`, `data:`.
4. **Nonce-based CSP Level 3** with `'strict-dynamic'` (no `unsafe-inline` scripts, no `unsafe-eval`). See [headers.md](./headers.md).
5. **Safe JSON embedding:** Escape `<` as `\u003c`, `>` as `\u003e`, `&` as `\u0026`, `\u2028`, `\u2029` when injecting JSON inside HTML `<script>` blocks.
6. **Zero auth secrets in JS-readable storage:** Keep session cookies `HttpOnly` so XSS cannot trivially steal long-lived tokens.

---

## 3. Vulnerable vs Hardened Patterns

### React / Next.js
```tsx
// VULNERABLE: Raw HTML injection & javascript: protocol allowed
export function CommentCardBad({ htmlBody, website }: { htmlBody: string; website: string }) {
  return (
    <div>
      <a href={website}>Website</a>
      <div dangerouslySetInnerHTML={{ __html: htmlBody }} />
    </div>
  );
}

// HARDENED: Strict URL scheme check + DOMPurify allowlist
import DOMPurify from 'isomorphic-dompurify';

export function safeHref(rawUrl: string): string | null {
  try {
    const parsed = new URL(rawUrl, 'https://example.com');
    if (parsed.protocol === 'https:' || parsed.protocol === 'http:' || parsed.protocol === 'mailto:') {
      return parsed.protocol === 'mailto:' ? parsed.toString() : rawUrl.startsWith('/') ? rawUrl : parsed.toString();
    }
    return null;
  } catch {
    return null;
  }
}

export function CommentCardSafe({ htmlBody, website }: { htmlBody: string; website: string }) {
  const cleanHtml = DOMPurify.sanitize(htmlBody, {
    ALLOWED_TAGS: ['p', 'br', 'strong', 'em', 'code', 'pre', 'ul', 'ol', 'li', 'a', 'blockquote'],
    ALLOWED_ATTR: ['href', 'title'],
    ALLOW_DATA_ATTR: false,
    ALLOWED_URI_REGEXP: /^(?:https?:|mailto:|\/)/i,
  });

  const validUrl = safeHref(website);

  return (
    <div>
      {validUrl && (
        <a href={validUrl} rel="noopener noreferrer nofollow" target="_blank">
          Website
        </a>
      )}
      <div dangerouslySetInnerHTML={{ __html: cleanHtml }} />
    </div>
  );
}
```

### Safe JSON-LD in Next.js
```ts
export function serializeJsonForScriptTag(value: unknown): string {
  return JSON.stringify(value)
    .replaceAll('<', '\\u003c')
    .replaceAll('>', '\\u003e')
    .replaceAll('&', '\\u0026')
    .replaceAll('\u2028', '\\u2028')
    .replaceAll('\u2029', '\\u2029');
}
```

### PHP / Blade
```blade
{{-- VULNERABLE: Unescaped output --}}
<div>{!! $comment->body !!}</div>

{{-- HARDENED: Escaped by default; sanitize server-side with HTMLPurifier if rich text required --}}
<div>{{ $comment->body }}</div>
```

### Safe `postMessage` Listener
```ts
const TRUSTED_ORIGINS = new Set(['https://checkout.example.com']);

window.addEventListener('message', (event: MessageEvent) => {
  if (!TRUSTED_ORIGINS.has(event.origin)) return; // Reject untrusted origins strictly
  const parsed = messageSchema.safeParse(event.data);
  if (!parsed.success) return;
  handleVerifiedEvent(parsed.data);
});
```

---

## 4. Forbidden Patterns

- `innerHTML`, `outerHTML`, `document.write()`, `insertAdjacentHTML()` with dynamic data.
- `eval()`, `new Function()`, `setTimeout(string)`, `setInterval(string)`.
- Unsanitized `dangerouslySetInnerHTML`, Vue `v-html`, Angular `bypassSecurityTrustHtml`, Blade `{!! !!}`.
- Inline SVGs built from user input or rendered with `<img src="data:image/svg+xml,...">` / direct browser navigation to uploaded SVGs.
- Spread props from untrusted JSON onto DOM elements (`<div {...untrustedObj} />`).

---

## 5. Negative Test Cases

- [ ] `<script>alert(1)</script>` and `<img src=x onerror=alert(1)>` render inert text (never execute).
- [ ] `javascript:alert(1)` and `JaVaScRiPt:alert(1)` and `data:text/html,<script>...` URLs are rejected/stripped.
- [ ] Rich-text payload `{"bio": "</script><script>alert(1)</script>"}` inside JSON-LD script block does not break out of `<script>`.
- [ ] `<svg onload=alert(1)>` uploaded or pasted is rejected or neutralized with `Content-Disposition: attachment` on isolated domain.
- [ ] `window.postMessage` from an untrusted origin is silently dropped.

---

## 6. Audit Verification Items

- [ ] ESLint security rules ban `dangerouslySetInnerHTML` (except wrapped sanitizer helper), `eval`, and `no-script-url`.
- [ ] Nonce-based CSP verified active with zero console violations on critical user flows.
- [ ] Server-side HTML sanitization applied for persisted rich text (emails, PDFs, exports).
