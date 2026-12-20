# Release Notes — `[Product Name]` `v[X.Y.Z]`

- **Release Date:** `[YYYY-MM-DD]`
- **Release Tag / Digest:** `[vX.Y.Z / sha256:...]`
- **Rollout Status:** `[Canary X% | General Availability]`
- **Audience:** `[Customer-Facing | Internal Engineering | Partner API]`

---

## Highlights

2–3 bullet points summarizing the highest-value improvements in plain outcome-oriented language.

- **[Headline]:** `[What users can now do and why it matters.]`
- **[Headline]:** `[Key reliability, speed, or security win.]`

---

## Changes by Category

### Added
- `[New feature or additive API capability]` (`#PR` / link to docs)

### Changed
- `[Behavioral improvement or UX refinement]`

### Fixed
- `[User-visible bug fix — concise root symptom resolved]`

### Security
- `[Non-sensitive summary of patched dependency/hardening — do NOT expose exploit details prior to customer rollout window]`

### Deprecated / Removed
- `[Feature/endpoint deprecated]`, replacement: `[New path]`, sunset date: `[YYYY-MM-DD]`

---

## Breaking Changes & Required Actions

> Omit this section or explicitly write `None.` for backward-compatible releases.

- **Action required:** `[Env var added / API field renamed / minimum mobile app version bumped]`
- **Migration guide:** `[Link to migration guide or exact step]`

---

## Verification & Rollback Info (Internal)

- **Smoke / E2E status:** `[Passed — link to CI run]`
- **DB migrations applied:** `[None | Expand-only: migration name]`
- **Previous rollback tag:** `[vX.Y.Z-prev]`
- **Monitoring dashboard:** `[URL]`
- **Release Manager / On-Call:** `[Name]`
