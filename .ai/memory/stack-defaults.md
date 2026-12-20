# Memory: Opinionated Stack Defaults

> **Purpose:** Default production-proven technology choices when starting a new project or module without explicit contrary requirements. Do **not** swap defaults arbitrarily; justify deviations in an ADR.

---

## 1. Web & Full-Stack Defaults

| Concern | Default Choice | Approved Alternative | Avoid |
|---|---|---|---|
| Full-stack web framework | **Next.js (App Router, TS)** | React + Vite SPA + Express API | Legacy CRA, mixed Pages/App chaos |
| Styling & tokens | **Tailwind CSS v4 + CSS variables + `cva`** | CSS Modules (isolated libs) | Unscoped global CSS, runtime CSS-in-JS in RSC |
| Accessible UI primitives | **Radix UI / React Aria** (via shadcn-style owned components) | Headless UI | Opaque bloated UI kits hiding a11y bugs |
| Client server-state | **TanStack Query v5** | SWR (simple reads) | `useEffect` fetchers, Redux for API cache |
| Global UI state | **Zustand** (minimal) | React Context (low-freq theme/auth) | Giant single monolithic global store |
| Forms & validation | **React Hook Form + Zod** | Server Actions + Zod | Unvalidated controlled form soup |
| Tables (CRM/ERP) | **TanStack Table + TanStack Virtual** | AG Grid (heavy enterprise Excel UX) | Unvirtualized 5,000-row HTML tables |
| Charts | **Recharts / ECharts** (lazy-loaded) | Visx (custom viz) | Shipping heavy chart libs in initial bundle |
| Motion (Web) | **Motion (Framer Motion)** + CSS transitions | GSAP (complex scroll timelines) | Animating layout properties (`top`/`width`/`height`) |
| 3D / WebGL | **Three.js + React Three Fiber + drei** | Vanilla Three.js (non-React embeds) | Uncompressed GLB/FBX, un-disposed scenes |

---

## 2. Backend, API & Queue Defaults

| Concern | Node / TS Default | PHP Default |
|---|---|---|
| Framework | **Express 5** (or Fastify for extreme throughput) | **Laravel 11/12** or slim Clean PHP (PSR-7/15) |
| Validation | **Zod** (single source of truth) | **FormRequest** / `symfony/validator` |
| DB access | **PostgreSQL (`pg` / Drizzle / Prisma)** | **PDO (prepared)** / **Eloquent** (strict mode) |
| Auth / Passwords | **Session cookies (HttpOnly) / OIDC** + **Argon2id** | **Sanctum/OIDC** + **Argon2id** |
| Logging | **Pino** (structured JSON + redaction) | **Monolog** (JSON formatter + processor redaction) |
| Queues / Jobs | **BullMQ** (Redis-backed) | **Laravel Horizon** (Redis) |
| Email | **Resend / Postmark / SES** (via port interface) | Same via Laravel Mail / Symfony Mailer |
| Object Storage | **S3-compatible (R2 / AWS S3 / MinIO)** with presigned URLs | Same via Flysystem |
| API Docs | **OpenAPI 3.1** generated from Zod/contract | **OpenAPI 3.1** (Scramble / L5-Swagger) |

---

## 3. Data, Mobile & Observability Defaults

| Concern | Default Choice |
|---|---|
| Primary Database | **PostgreSQL 16/17** (SaaS/CRM/ERP/Billing) |
| Alternate SQL | **MySQL 8.x** (when hosting/legacy PHP requires it) |
| Document Store | **MongoDB 7+** (catalogs, flexible schemas, logs — never double-entry ledgers) |
| Cache / Rate Limit / Locks | **Redis 7+** |
| Mobile App | **React Native (Expo SDK 52+, New Arch, TypeScript, FlashList, Reanimated, SecureStore)** |
| Testing | **Vitest** (unit/int), **Supertest** (HTTP), **Playwright** (web E2E), **Pest/PHPUnit** (PHP), **Maestro** (mobile E2E) |
| Observability | **OpenTelemetry** (traces/metrics), **Sentry** (sanitized errors), structured JSON logs |
| CI/CD & Containers | **GitHub Actions**, multi-stage non-root **Docker**, **gitleaks**, Dependabot |
