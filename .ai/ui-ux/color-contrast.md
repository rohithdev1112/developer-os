# Color System & Contrast Specification (WCAG 2.2 AA & APCA)

> **Scope:** Perceptually uniform OKLCH palette design, WCAG 2.2 AA contrast enforcement, APCA perceptual guidance, semantic status pairs, data visualization palettes, and color-vision deficiency safety.  
> **Companion:** [design-tokens.md](./design-tokens.md) · [dark-mode.md](./dark-mode.md) · [accessibility-wcag.md](./accessibility-wcag.md)

---

## 1. Why OKLCH (`MUST` for New Systems)

Use **OKLCH** (`oklch(L C H)`) rather than HSL/RGB for authoring color ramps:
- **Perceptual lightness (`L`)** predicts human brightness and contrast far more accurately than HSL `L` (HSL yellow `50%` looks dazzlingly bright while HSL blue `50%` looks dark).
- **Predictable accessible ramps:** Two hues at equal `L` and moderate `C` produce consistent visual weight across badges, charts, and buttons.
- **Wide-gamut ready:** Automatically maps gracefully to sRGB on legacy displays and Display-P3 on modern Apple/OLED screens.

---

## 2. Contrast Standards (WCAG 2.2 AA Mandatory + APCA Advisory)

| Content Class | WCAG 2.2 AA Minimum (Hard Gate) | APCA `Lc` Advisory Target | Notes |
|---|---|---|---|
| Body text (`< 18px` normal, `< 14px` bold) | **4.5 : 1** | `Lc >= 60` (`Lc >= 75` for comfortable long prose) | Includes inputs, helper text, muted labels, table cells |
| Large text (`>= 24px` normal, `>= 18.66px` bold) | **3.0 : 1** | `Lc >= 45` | Headings, hero KPIs |
| Non-text UI boundaries (input border, focus ring, icon button, chart stroke, active tab) | **3.0 : 1** | `Lc >= 30` | Against immediately adjacent background |
| Placeholder text (if ever used) | **4.5 : 1** | `Lc >= 60` | Never rely on placeholders as labels |
| Disabled controls | Exempt (WCAG 1.4.3) | `Lc >= 25` recommended | Still visually legible enough to recognize existence |
| Focus indicator (`2px` outline) | **3.0 : 1** vs both adjacent colors | — | Meet WCAG 2.2 SC 2.4.11 / 2.4.13 |

> **APCA Note:** WCAG 2.x luminance ratio is the current legal/compliance standard (ADA, EAA, Section 508). Use APCA as a **secondary perceptual check** — especially in dark mode, where WCAG 2.x overestimates contrast of light text on very dark backgrounds and underestimates dark text on mid-bright saturated colors.

---

## 3. Neutral-First Visual Budget

Follow the **90 / 8 / 2** enterprise distribution rule:
- **~90% Neutral surfaces & text:** Canvas, cards, borders, headers, body copy, table rows. Tinted ever so slightly toward brand hue (`C: 0.002–0.014`) for cohesion without feeling monochrome or sterile.
- **~8% Secondary/Structural emphasis:** Subtle fills, active row tint, secondary badges, chart gridlines.
- **~2% Brand accent & semantic status:** Primary CTA, active nav indicator, focus rings, critical alerts, key chart series.

If everything is accented, nothing is prioritized.

---

## 4. Semantic Status System (Never Color Alone)

Every status uses a **4-token bundle** (`bg`, `border`, `text`, `solid`) plus mandatory **icon + concise label** (never a bare colored dot without accessible text or shape cue):

| Semantic Role | Meaning | Text/Icon Cue | Color-Blind Safe Pairing |
|---|---|---|---|
| `success` | Paid, Active, Verified, Saved, Passed | Check circle icon + label (`Paid`) | Green hue (`H ~150`) — differentiated from danger by icon shape & lightness |
| `warning` | Pending, Expiring, Partial, Degraded | Alert triangle icon + label (`Overdue soon`) | Amber hue (`H ~72–80`) — **use dark amber text (`L <= 42%`) on light bg**; yellow/amber fails white text! |
| `danger` | Failed, Overdue, Voided, Error, Destructive | X-circle / octagon icon + label (`Failed`) | Red hue (`H ~25`) — always paired with explicit verb or noun |
| `info` | Draft, Processing, Syncing, Informational | Info / clock icon + label (`Processing`) | Sky/blue hue (`H ~235`) |
| `neutral` | Archived, Disabled, Unassigned, Closed | Minus / dot icon + label (`Archived`) | Low-chroma neutral |

### Amber Contrast Trap (`MUST NOT`)
White text (`#FFFFFF`) on pure yellow or bright amber (`#F59E0B`) fails WCAG (`~2.15:1`). On amber buttons/badges either:
- Use dark neutral/amber ink (`oklch(22% 0.05 70)`) on bright amber fill, **or**
- Darken the amber solid fill to `oklch(48% 0.14 68)` and verify `>= 4.5:1` with white ink.

---

## 5. Data Visualization & Chart Palettes

- **Categorical series (max 6–8 distinct hues before grouping into "Other"):** Use an Okabe-Ito-derived or CVD-validated palette (distinguishable under deuteranopia, protanopia, and tritanopia).
- **Sequential scales (heatmaps, choropleths):** Monotonic OKLCH lightness ramp (light → dark) so users read magnitude from brightness alone, even in grayscale print.
- **Diverging scales (variance vs target, P&L delta):** Neutral midpoint at `0`, two perceptually balanced opposing hues (e.g., teal/blue for positive vs terracotta/vermilion for negative — avoid pure red/green alone when possible).
- **Non-color redundancy:** Pair line series with distinct dash patterns/markers or direct end-labels; keep gridlines subtle (`border-subtle`), axis labels `>= 4.5:1`.

---

## 6. Color-Blind & Forced-Colors Safety

- Test key workflows in DevTools Vision Deficiency emulation (`Deuteranopia`, `Protanopia`, `Tritanopia`, `Achromatopsia`).
- Support Windows High Contrast / `forced-colors: active` using `Canvas`, `CanvasText`, `Highlight`, `ButtonText` fallbacks on focus rings, borders, and active tabs — never rely solely on `background-color` change to indicate selected state (add a `1px–2px` border or checkmark).

---

## 7. Verification Checklist

- [ ] Every text/background pair (normal, muted, link, placeholder, badge, tooltip, toast) passes `>= 4.5:1`.
- [ ] Every input border, focus ring, icon-only button, and active tab indicator passes `>= 3.0:1`.
- [ ] Warning/amber badges verified with dark ink or darkened fill.
- [ ] Status states always pair color + icon + text label (or pattern/shape in charts).
- [ ] Tested with grayscale & deuteranopia simulation; critical diffs remain unmistakable.
