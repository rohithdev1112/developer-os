# Landing Page Project Blueprint

> **Template ID:** `landing-page`  
> **Canonical Sources:** [AGENTS.md](../../AGENTS.md) · [Standards Index](../../.ai/standards/README.md) · [Landing Pages Stack Standard](../../stack-standards/domains/landing-pages.md) · [Landing Pages Spec](../../.ai/domains/landing-pages.md) · [Conversion UX](../../.ai/ui-ux/landing-page-conversion.md)

---

## 1. Standard Folder Structure

```text
landing-page/
├── src/
│   ├── middleware.ts                   # Edge A/B variant bucketing, geo/consent flags, security headers
│   ├── app/
│   │   ├── (campaigns)/
│   │   │   └── [slug]/
│   │   │       └── page.tsx            # Focused single-page funnel (zero distracting global nav chrome)
│   │   ├── thank-you/
│   │   │   └── page.tsx                # Dedicated post-conversion route (SLA expectation / calendar embed)
│   │   └── api/
│   │       ├── conversions/route.ts    # Idempotent form submit -> Turnstile -> rate limit -> DB -> outbox/CAPI
│   │       ├── exposures/route.ts      # Batched experiment exposure event ingestion
│   │       └── canary/route.ts         # Authenticated synthetic health check (excluded from ROAS & CRM spam)
│   ├── sections/                       # Progressive conviction flow (no multi-page CMS bloat)
│   │   ├── hero/                       # Outcome headline, crisp subhead, 1 primary CTA, micro-proof, poster visual
│   │   ├── social-proof/               # Quantified outcomes, verified logos, role-attributed testimonials
│   │   ├── value-pillars/              # Pain-to-solution alternating scannable blocks
│   │   ├── how-it-works/               # 3-step low-friction onboarding sequence
│   │   ├── risk-reversal/              # Concise FAQ accordion, pricing anchor, compliance/guarantee badges
│   │   └── final-cta/                  # Focused repeat of the single primary action
│   ├── modules/
│   │   ├── experiments/                # Edge variant registry, consistent hash bucketing, exposure logger
│   │   ├── attribution/                # Bounded UTM, referrer & click-ID capture (first-touch & last-touch)
│   │   ├── conversion/                 # Minimal/progressive-disclosure form, idempotency token, DB-first repo
│   │   ├── capi-dispatch/              # Backend-only Meta CAPI / Google Enhanced Conversions (event_id dedup)
│   │   └── consent/                    # Regional consent gating before hashing/sending ad conversion payloads
│   ├── components/
│   │   └── ui/                         # Lightweight accessible Button, Input, Accordion, Scrim wrappers
│   └── lib/                            # Redirect allow-list validator, Turnstile verifier, Redis limiter, env schema
├── public/                             # Preloaded AVIF/WebP hero posters, trust logos, favicons
├── tests/
│   ├── unit/                           # Bucketing determinism, UTM truncation, redirect allow-list, dedup key tests
│   ├── integration/                    # Idempotent submit, Turnstile/honeypot, DB-before-CAPI, unconsented suppression
│   └── e2e/                            # Playwright mobile funnel, zero-CLS variant test, double-tap & canary flows
├── db/
│   └── migrations/                     # Expand-contract SQL migrations (conversions, exposures, capi_outbox)
├── .env.example                        # Placeholder-only campaign, CAPI, Turnstile, DB, Redis, and canary vars
├── next.config.ts                      # Edge caching, security headers, bundle budget hints
├── tsconfig.json                       # Strict TypeScript config
└── package.json                        # Scripts, deps, pinned packageManager
```

- Isolate each campaign's copy, experiment definitions, and conversion schema so retiring losing experiments deletes zero shared layout logic.

---

## 2. Architecture Document

### Layers & Responsibilities

| Layer | Directory | Allowed Dependencies | Forbidden Responsibilities |
|---|---|---|---|
| Edge Middleware | `src/middleware.ts` | `src/modules/experiments` (pure hash logic) | DB calls, client-side headline swaps, leaking secrets |
| Campaign Routes & API | `src/app/` | `src/sections/*`, `src/modules/*`, `src/lib/*` | Global nav leakage on paid variants, unvalidated `?next=` redirects |
| Funnel Sections | `src/sections/*` | `src/components/ui` | Heavy chart/video/WebGL bundles blocking first paint, scroll-jacking |
| Conversion & Growth Modules | `src/modules/*` | `src/lib/*`, DB/Redis/CAPI clients | Firing CAPI before DB commit or on unconsented/bot hits |
| Core Utilities | `src/lib/` | Zod, crypto/SHA-256, Redis/DB clients | Campaign-specific copy or client tracking scripts |

### Trust Boundaries & Data Flow

1. **Edge Zero-Flicker A/B Routing:** Incoming requests hit `src/middleware.ts`, which hashes/reads the consistent bucketing cookie and routes deterministically to a cached variant key (`control` vs treatment) with variant-aware cache separation (`Vary` / rewritten path). Exposure events log **only** when the user reaches the tested surface.
2. **Entry Attribution Persistence:** Landing captures `utm_source`, `utm_medium`, `utm_campaign`, `utm_term`, `utm_content`, `gclid`/`fbclid`/`msclkid`, `referrer`, and `landing_path`, sanitizing and bounding each field (max 128 chars, control chars stripped). Both **first-touch** and **last-touch** snapshots travel with the conversion submit.
3. **Abuse-Proof Idempotent Conversion:** Submitting the minimal/progressive-disclosure form disables the button with loading state, sends a client idempotency token, and hits `/api/conversions` -> server-side Turnstile verification + screen-reader-safe honeypot -> Redis IP/email rate limiting -> Zod validation -> **durable PostgreSQL insert** (`event_id` generated/deduplicated) -> response directs user to explicit thank-you state or `/thank-you` (validating any `?next=` strictly against relative single-slash paths or host allow-list).
4. **Backend-Only Deduplicated CAPI Dispatch:** An outbox worker reads qualified, **consented** conversions post-commit and dispatches Meta CAPI / Google Enhanced Conversions using the shared `event_id` deduplication key and SHA-256 normalized email hash (strictly suppressed when consent is denied or flagged as synthetic canary/bot).
5. **Synthetic Conversion Canary:** Every 15 minutes an external monitor hits the funnel and submits a tagged synthetic lead (`canary_synthetic_check`) authenticated via `CANARY_SECRET_TOKEN` (excluded from ROAS, CRM sales notifications, and CAPI), paging P1 immediately on failure.

### Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Client-side A/B tool causes CLS/flicker & corrupts data | Assign variants strictly at edge middleware with zero-JS swap and variant-specific caching. |
| Broken conversion form silently burns paid ad spend | 15-min synthetic end-to-end canary + P1 alert on non-2xx or failed DB persistence. |
| Bot traffic poisons ad-network bidding feedback loop | Turnstile + honeypot + Redis rate limit + server qualification gate **before** CAPI dispatch. |
| Bloat from synchronous marketing pixels tanks mobile LCP | Consent-gate pixels, defer/offload via worker/partytown, audit third-party weight monthly. |
| Open redirect phishing via `?next=` / `?redirect=` | Strict allow-list accepting only relative single-slash paths or approved hostnames. |
| Double-taps on mobile create duplicate leads/CAPI counts | Disable submit button + idempotency key in DB + shared `event_id` dedup on CAPI dispatch. |
| Clickbait variant wins CTR but destroys sales revenue | Pair conversion rate with guardrail metrics (bounce, LCP, lead-to-qualified-opportunity rate) & full-week sample math. |

### Non-Negotiable Invariants

- Zero distracting global header/footer nav links on paid-acquisition campaign variants.
- Mobile p75 `LCP <= 1.5 s` (hard fail `> 2.2 s`) and initial route JS `<= 80–120 KB` gzipped.
- Zero CAPI conversion dispatches before durable DB commit, bot check, and consent check.
- Zero reflected XSS from echoed query/UTM parameters and zero unvalidated `?next=` redirects.
- Zero synthetic canary tags ever forwarded to ad platforms or sales CRM notifications.

---

## 3. Naming Conventions

| Artifact | Convention | Example Pattern |
|---|---|---|
| Campaign routes | Short `kebab-case` intent slug | `/lp/zero-downtime-migrations`, `/launch/v2` |
| Experiment keys | `exp_<page>_<hypothesis>_<YYYYQN>` | `exp_signup_hero_cta_2026q4` |
| Variant IDs | `control` + descriptive treatment | `control`, `variant_short_form`, `variant_poster_hero` |
| Attribution fields | Standard UTM & click-ID keys (bounded) | `utm_source`, `utm_medium`, `utm_campaign`, `gclid`, `fbclid`, `msclkid` |
| Conversion events | `snake_case` milestone + shared `event_id` | `hero_cta_clicked`, `lead_converted`, `demo_booked` |
| Canary tag | Reserved identifier excluded from ROAS | `canary_synthetic_check` |
| Outbox statuses | Lowercase state enum | `pending`, `dispatched`, `suppressed_no_consent`, `failed` |
| Public env vars | `NEXT_PUBLIC_` prefix (non-secret only) | `NEXT_PUBLIC_SITE_URL` |

Refer to [naming.md](../../.ai/standards/naming.md).

---

## 4. Git Strategy

Follow [git.md](../../.ai/standards/git.md) and [commit-conventions.md](../../.ai/standards/commit-conventions.md):

- **Conventional Commits:** `feat:`, `fix:`, `perf:`, `exp:`, `refactor:`, `test:`, `docs:`, `ci:`, `chore:` with campaign/funnel scopes (e.g., `feat(lp):`, `perf(hero):`, `exp(signup-cta):`, `fix(capi):`).
- **Mandatory experiment cleanup commits:** Immediately open a follow-up removal PR deleting losing variant branches, dead flags, and orphaned CSS once an experiment concludes.
- **No secrets or real lead payloads:** Gitignore `.env*` (except `.env.example`) and any CSV/JSON lead exports.

---

## 5. Branch Strategy

Follow [branching.md](../../.ai/standards/branching.md) and [branch-strategy.md](../../docs/branch-strategy.md):

- **`main`:** Always live-ready production campaign baseline; protected (PR required, Lighthouse/bundle/security CI green, human review, no force-push).
- **Short-lived branches:** `feat/<ticket>-<slug>`, `exp/<experiment-key>`, `cleanup/<experiment-key>`, `fix/<ticket>-<slug>`, `perf/<ticket>-<slug>`.
- **Environment mapping:**
  - Feature / experiment PR -> Preview deploy (`noindex`) with synthetic Lighthouse mobile check and A/B cookie verification.
  - `main` merge -> Staging verification (full DB/Turnstile/outbox/canary dry run with test ad event IDs).
  - Production release / tag -> Zero-downtime deploy + immediate canary verification before increasing paid traffic budget.
- **Hotfix flow:** `hotfix/<ticket>-<slug>` directly from prod tag whenever a canary fires P1 or a live ad link breaks.

---

## 6. Project Initialization Workflow

- [ ] **1. Copy template pack:** Place `README.md` and `.env.example` at repo root; place `blueprint.md`, `checklists.md`, and `template.manifest.json` under `docs/project-template/`.
- [ ] **2. Sync AI governance:** Run `scripts/sync-ai-config.ps1` (or `.sh`) and copy Section 7 into `.ai/memory/project-standards.md`.
- [ ] **3. Configure toolchain & ultra-lean Next.js:** Pin Node 22 LTS (`.nvmrc`), strict `tsconfig.json`, Tailwind tokens, subsetted WOFF2 fonts, bundle analyzer gate (`<= 120 KB` gz), and security headers in `next.config.ts`.
- [ ] **4. Author single-page campaign sections:** Build Hero (poster-first, scrim contrast `>= 4.5:1`), Social Proof, Value Pillars, 3-Step How It Works, FAQ/Risk Reversal, Final CTA, and `/thank-you` — omit global header/footer leakage on paid variants.
- [ ] **5. Implement Edge A/B middleware:** Set up `src/middleware.ts` with deterministic hashed bucketing cookie, variant-aware cache keys, and conditional exposure event logging.
- [ ] **6. Implement attribution capture:** Persist bounded (max 128 char) sanitized first-touch & last-touch `utm_*`, click IDs, `referrer`, and `landing_path`.
- [ ] **7. Provision DB, Redis & idempotent intake:** Run expand-contract migrations for `conversions`, `exposures`, and `capi_outbox`; wire Turnstile + honeypot + Redis rate limit + idempotency key + redirect allow-list.
- [ ] **8. Implement backend-only CAPI dispatcher:** Send Meta CAPI / Google Enhanced Conversions asynchronously post-commit with shared `event_id` dedup and consent-gated SHA-256 email hashing.
- [ ] **9. Wire canary endpoint & P1 paging:** Implement `/api/canary` authenticated with `CANARY_SECRET_TOKEN` tagged `canary_synthetic_check` and schedule 15-minute synthetic probes.
- [ ] **10. Wire Docker & CI:** Adapt [nextjs.Dockerfile](../../docker/nextjs.Dockerfile), [ci-nextjs.yml](../../.github/workflows/ci-nextjs.yml), and [security-scan.yml](../../.github/workflows/security-scan.yml) with mobile Lighthouse and JS bundle gates.
- [ ] **11. Run pre-launch adversarial tests:** Verify open-redirect blocking, reflected XSS on UTMs, double-tap idempotency, unconsented CAPI suppression, and zero A/B CLS flicker.
- [ ] **12. Complete checklists:** Sign off [checklists.md](./checklists.md) before enabling paid ad traffic.

---

## 7. AI Project Context Template

Copy the skeleton below into the target repository's `.ai/memory/project-standards.md` and replace `<PLACEHOLDER>` values. **Do not copy external skill repositories into the project;** resolve them through [.ai/skills/registry.json](../../.ai/skills/registry.json).

```text
# Project Standards — <PROJECT_NAME>

## Project Identity
- Template: landing-page (Single-Page Conversion Funnel / A-B / UTM / CAPI)
- Campaign Goal & Primary CTA: <e.g., Book Demo / Join Waitlist / Start Trial>
- Traffic Sources: <Paid Search / Paid Social / Product Launch / Email>
- Ad Platforms (CAPI): <Meta CAPI / Google Enhanced Conversions / None>
- Owner / Growth & Eng Lead: <TEAM_OR_HANDLE>

## Stack & Architectural Rules
- Framework: Next.js App Router + Edge Middleware (zero-flicker A/B variant routing)
- Layout Rule: Single-page progressive conviction flow; zero distracting global nav on paid variants
- Budgets: Mobile p75 LCP <= 1.5s (hard max 2.2s), INP <= 150ms, CLS <= 0.05, JS <= 80-120KB gz
- Attribution: Bounded first-touch + last-touch UTMs and click IDs (max 128 chars each)
- Conversions: Minimal/progressive form, idempotency token, Turnstile + honeypot + Redis limit, DB-first
- CAPI Dispatch: Backend-only post-commit with shared event_id dedup & consent-gated SHA-256 email hash
- Reliability: 15-min synthetic canary (canary_synthetic_check) excluded from ROAS & CRM alerts

## External AI Skills (Registry References Only — Zero Vendoring)
- Registry Path: .ai/skills/registry.json
- Recommended Skills Tags: landing-page, frontend, ui, design-system, motion, testing
- Skill IDs to Resolve via load-skill.mjs:
  - frontend-design (anthropic) — fallback: .ai/ui-ux/README.md
  - ui-ux-system (ui-ux-pro-max) — fallback: .ai/ui-ux/design-tokens.md
  - motion-polish (emilkowalski) — fallback: .ai/ui-ux/motion-microinteractions.md
  - webapp-testing (anthropic) — fallback: .ai/testing/e2e-playwright.md
- Precedence: User request (safe) > AGENTS.md & .ai/security/* > stack-standards/domains/landing-pages.md > External skills

## Hard Constraints (Never Violate)
- Keep distinct from multi-page corporate CMS sites (use business-portfolio template instead).
- Never implement client-side JS A/B headline swaps that cause CLS/flicker.
- Never fire CAPI conversion events before DB commit, bot checks, or user consent.
- Never allow unvalidated ?next=/?redirect= targets or echo unescaped UTM query strings.
- Never ship unverified testimonials, fake urgency timers, or unapproved pricing claims.

## Project-Specific Decisions & ADRs
- <ADR-001: Experiment bucketing key, sample-size calculator & guardrail metrics>
- <ADR-002: Attribution cookie TTL, first/last-touch schema & consent jurisdictions>
- <ADR-003: Ad-network CAPI destinations & event_id deduplication contract>
- <ADR-004: Synthetic canary schedule, SLA response promise & P1 escalation>
```
