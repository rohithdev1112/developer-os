# SEO, Metadata & Structured Data Standards

> **Scope:** Next.js App Router Metadata API, canonical URLs, crawlability (`robots.ts` / `sitemap.ts`), Open Graph/Twitter cards, safe JSON-LD structured data, and multi-locale `hreflang` hygiene.  
> **Companion:** [nextjs-standards.md](./nextjs-standards.md), [performance.md](./performance.md), [security-frontend.md](./security-frontend.md), [accessibility.md](./accessibility.md).

---

## 1. Public vs. Authenticated Route Indexing Policy

| Route Group | `robots` Policy | Metadata Goal |
|---|---|---|
| `(marketing)` / public docs / catalog / blog | `index: true, follow: true` | Full SEO, canonical, OG/Twitter, JSON-LD |
| `(auth)` (login, register, reset, invite) | `index: false, follow: false` | Branded title only; zero index bloat |
| `(app)` (authenticated tenant workspace, invoices, CRM) | `index: false, follow: false` | Clean tab title; block in `robots.ts` **and** auth-gate |

**Security note:** `robots.txt` is **not** an access-control mechanism. Private/tenant pages must enforce server-side authentication and authorization even when disallowed in `robots.ts`.

---

## 2. Metadata API Standard (Next.js App Router)

- Define root defaults in `app/layout.tsx` including `metadataBase` (from validated `env.NEXT_PUBLIC_SITE_URL`), `title.template`, and baseline `openGraph`.
- Generate dynamic per-resource metadata via `generateMetadata()` wrapping the underlying DAL query in React `cache()` so `generateMetadata` and `page.tsx` execute **one** DB query, not two.
- Always set an explicit **canonical URL** (`alternates.canonical`) on indexable pages to prevent duplicate-content penalties from UTM/query parameters.
- For non-existent/deleted entities inside `generateMetadata`, call `notFound()` so proper HTTP `404` status is returned (avoid soft-404 `200 OK` pages).

```ts
import type { Metadata } from 'next';

export const metadata: Metadata = {
  metadataBase: new URL(process.env.NEXT_PUBLIC_SITE_URL ?? 'https://example.com'),
  title: {
    default: 'Acme Workspace',
    template: '%s | Acme Workspace',
  },
  description: 'Multi-tenant operations, CRM, and billing platform.',
  robots: {
    index: true,
    follow: true,
  },
  openGraph: {
    type: 'website',
    locale: 'en_US',
    siteName: 'Acme Workspace',
  },
  twitter: {
    card: 'summary_large_image',
  },
};
```

- Title length target: **50–60 characters**, unique per page, primary topic first.
- Meta description target: **140–160 characters**, accurate human-readable summary (no keyword stuffing).
- Open Graph images: generate dynamically via `opengraph-image.tsx` (`1200×630` PNG) or serve optimized absolute HTTPS URLs with descriptive `alt`.

---

## 3. `sitemap.ts` & `robots.ts`

- Expose dynamic `app/sitemap.ts` listing **only** canonical, public, `200 OK`, indexable URLs with accurate `lastModified` timestamps. Never include authenticated routes, paginated filter combinations, or staging URLs.
- Split sitemaps when URL count approaches 50,000 using `generateSitemaps()`.
- Expose `app/robots.ts` disallowing private app prefixes (`/app/`, `/api/`, `/auth/`) and pointing to `sitemap.xml`.
- For staging/preview deployments, enforce `X-Robots-Tag: noindex, nofollow` at HTTP header/middleware level so preview branches never rank in search engines.

---

## 4. Safe JSON-LD Structured Data

Include Schema.org JSON-LD (`Organization`, `WebSite`, `Product`, `Article`, `BreadcrumbList`, `FAQPage`) on relevant public pages.

**Critical XSS Safeguard:** When serializing JSON-LD inside a `<script type="application/ld+json">` tag, **escape `<` as `\u003c`** (along with `>` / `&` optionally) so untrusted strings containing `</script>` can never break out of the script element and execute XSS:

```tsx
export function JsonLd({ data }: { readonly data: Record<string, unknown> }) {
  const safeJson = JSON.stringify(data).replaceAll('<', '\\u003c');
  return (
    <script
      type="application/ld+json"
      // Safe only because JSON.stringify output is strictly escaped for HTML script context
      dangerouslySetInnerHTML={{ __html: safeJson }}
    />
  );
}
```

- Validate generated structured data against Google Rich Results Test / Schema.org Validator.
- Ensure JSON-LD data accurately reflects visible page content (misleading structured data risks manual search penalties).

---

## 5. Multi-Locale (`hreflang`), Links & Semantic HTML

- For internationalized sites, emit reciprocal `alternates.languages` (`en`, `es`, `x-default`) pointing to canonical absolute URLs.
- Use crawlable `<Link href="...">` elements for pagination and navigation—never JS-only `onClick={() => router.push(...)}` cards for indexable content.
- Use clean, lowercase, hyphenated URL slugs (`/docs/api-authentication`), single `<h1>` per page, logical heading order, and descriptive link text (never `"click here"`).

---

## 6. Anti-Patterns (Review Rejections)

- Interpolating unescaped dynamic strings into `<script type="application/ld+json">` (`</script>` breakout XSS).
- Allowing staging/preview environments or authenticated `/app` routes to be indexed.
- Duplicate `<title>` / missing canonical URLs across filtered catalog pages.
- Returning `200 OK` with "Product not found" text instead of calling `notFound()` (`404` / `410`).
- Using `router.push` on `<div>` elements for public navigation links (uncrawlable).
- Hardcoding `http://localhost:3000` in `metadataBase`, canonicals, or `sitemap.xml`.
