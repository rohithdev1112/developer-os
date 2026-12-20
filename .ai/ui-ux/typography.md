# Typography Engineering Specification

> **Scope:** Modular type scales, font loading performance, optical tracking, OpenType numeric features, and vertical rhythm for enterprise SaaS and marketing surfaces.  
> **Companion:** [design-tokens.md](./design-tokens.md) · [responsive-design.md](./responsive-design.md) · [billing-invoice-ux.md](./billing-invoice-ux.md)

---

## 1. Font Family Discipline (`MUST`)

- Load **at most 2 font families** (e.g., 1 UI/editorial variable sans + 1 monospace for IDs/code/SKU/ledger references). A 3rd display serif is allowed only on editorial marketing sites with verified performance budget (`<= 120KB` total WOFF2 subsetted).
- Self-host via `next/font/local` or `next/font/google` (zero runtime CDN round-trip to `fonts.googleapis.com`, prevents GDPR IP leak and eliminates extra DNS/TLS handshake).
- Always configure metric-matched fallbacks (`size-adjust`, `ascent-override`, `descent-override`, handled automatically by `next/font`) to keep font-swap CLS `<= 0.01`.
- Prefer **variable fonts** (`wght` axis `400..700`) over loading 4–6 static weight files.
- Never load italics unless genuinely used in prose/editorial copy.

---

## 2. Canonical Modular Type Scale

Two calibrated profiles prevent oversized headings in dense CRM/ERP dashboards and cramped copy on landing pages.

### A. Enterprise Application Scale (Minor Third ~1.200, base `14px`)

| Token | Size (`rem` / `px`) | Line Height | Tracking | Weight | Usage |
|---|---|---|---|---|---|
| `--text-xs` | `0.75rem` / `12px` | `1.33` (`16px`) | `+0.01em` | `500` | Badges, table meta, keyboard hints (**hard floor**) |
| `--text-sm` | `0.8125rem` / `13px` | `1.38` (`18px`) | `0` | `400` / `500` | Dense table cells, sidebar nav, compact labels |
| `--text-base` | `0.875rem` / `14px` | `1.43` (`20px`) | `0` | `400` / `500` | Default app body, form inputs, descriptions |
| `--text-md` | `1rem` / `16px` | `1.50` (`24px`) | `-0.005em` | `500` / `600` | Card titles, dialog headers, primary input mobile floor |
| `--text-lg` | `1.25rem` / `20px` | `1.30` (`26px`) | `-0.015em` | `600` | Section headers, drawer titles |
| `--text-xl` | `1.5rem` / `24px` | `1.25` (`30px`) | `-0.02em` | `600` | Page H1, primary KPI figures |
| `--text-2xl` | `1.875rem` / `30px` | `1.20` (`36px`) | `-0.025em` | `600` / `700` | Executive summary / hero KPI totals |

> **Hard floor:** Never render body, label, or status text below `12px` (`0.75rem`).  
> **iOS zoom guard:** On mobile viewports (`< 768px`), `<input>`, `<select>`, and `<textarea>` font size `MUST` be `>= 16px` (`1rem`) to prevent Safari auto-zoom on focus.

### B. Marketing & Editorial Scale (Fluid `clamp()`)

```css
:root {
  --text-display: clamp(2.5rem, 1.8rem + 2.8vw, 4.25rem);   /* 40px → 68px */
  --text-h1:      clamp(2rem, 1.5rem + 2vw, 3rem);          /* 32px → 48px */
  --text-h2:      clamp(1.5rem, 1.25rem + 1.1vw, 2.25rem);  /* 24px → 36px */
  --text-h3:      clamp(1.25rem, 1.1rem + 0.5vw, 1.5rem);   /* 20px → 24px */
  --text-lead:    clamp(1.0625rem, 1rem + 0.25vw, 1.25rem); /* 17px → 20px */
  --text-body-lg: 1rem;                                      /* 16px */
}
```

- Display/H1: `line-height: 1.05–1.15`, `letter-spacing: -0.03em` to `-0.02em`, `text-wrap: balance`.
- Long-form prose: `line-height: 1.60–1.70`, `max-width: 65ch` (`58–68ch` optimal reading measure), `text-wrap: pretty`.

---

## 3. OpenType Numeric & Text Features (`MUST`)

| Context | CSS Feature | Rationale |
|---|---|---|
| Currency, invoices, KPIs, ledger columns, counters, timers | `font-variant-numeric: tabular-nums lining-nums;` | Prevents horizontal jitter during updates and keeps decimal columns vertically aligned |
| Order IDs, invoice numbers, API keys, SKUs, IBANs, hashes | `font-family: var(--font-mono); font-variant-numeric: slashed-zero tabular-nums;` | Distinguishes `0` vs `O`, `1` vs `l` vs `I` unambiguously |
| Prose headings & body paragraphs | `font-variant-numeric: proportional-nums oldstyle-nums;` (optional) | Natural kerning within running text |
| All-caps micro eyebrows / table headers | `text-transform: uppercase; letter-spacing: 0.05em;` | Restores inter-glyph breath at small sizes (limit to `<= 3` words) |
| Tight display headlines | `font-kerning: normal; font-optical-sizing: auto;` | Leverages optical size axis on variable fonts |

```css
.num-financial {
  font-variant-numeric: tabular-nums lining-nums;
  text-align: right;
  white-space: nowrap;
}

.code-id {
  font-family: var(--font-mono);
  font-variant-numeric: slashed-zero tabular-nums;
  letter-spacing: -0.01em;
}
```

---

## 4. Hierarchy & Anti-Patterns

- Establish hierarchy through **size + weight + color contrast** in combination — not weight `800`/`900` everywhere. Limit active weights per screen to `400` (regular), `500` (medium), `600` (semibold), and optionally `700` (bold for hero headlines only).
- **Avoid light weights (`300`/`200`)** on small text (`< 24px`) or in dark mode; subpixel antialiasing degrades readability rapidly.
- Use `overflow-wrap: anywhere` / `min-w-0` on flex/grid children containing long emails, URLs, or invoice references so containers never blow out horizontally.
- Truncate single-line table cells with `text-overflow: ellipsis` **only** when the full string is accessible via hover tooltip, focus expansion, or detail drawer — never silently discard critical financial or legal text.
- On dark backgrounds, add `-webkit-font-smoothing: antialiased; -moz-osx-font-smoothing: grayscale;` selectively on macOS to prevent halation bloat on crisp sans-serif glyphs; keep default subpixel rendering on light backgrounds where readability wins.

---

## 5. Internationalization (i18n) Headroom

- German, Finnish, and Russian labels expand **30–40%** over English; buttons and tabs `MUST` size to content with padding rather than fixed pixel widths.
- CJK (Chinese/Japanese/Korean) scripts require `line-height` bumped by `+0.15` to `+0.20` and zero negative letter-spacing (`letter-spacing: 0`).
- Use logical properties (`text-align: start`, `padding-inline-start`) so RTL locales (`ar`, `he`) mirror cleanly without overrides.
- Format numbers, currencies, and dates strictly with `Intl.NumberFormat` / `Intl.DateTimeFormat` using user locale + explicit time zone for timestamps.

---

## 6. Verification Checklist

- [ ] Max 2 font families loaded, self-hosted WOFF2, zero external font CDN calls.
- [ ] Zero text rendered below `12px`; mobile form controls `>= 16px`.
- [ ] All monetary, metric, timer, and date table columns apply `tabular-nums`.
- [ ] Prose columns constrained to `58–68ch`; headings use `text-wrap: balance`.
- [ ] Long IDs/emails wrap or truncate cleanly with zero horizontal overflow at `375px`.
