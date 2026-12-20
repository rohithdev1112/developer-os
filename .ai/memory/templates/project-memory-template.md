# Project Memory Template

> Copy to `.ai/memory/project-standards.md` inside a derived project. Keep factual, compact, and strictly free of secrets/PII.

## 1. Identity & Scope
- **Project Name:** `<PROJECT_NAME>`
- **Domain:** `<ERP | CRM | Billing | SaaS | Website | Landing Page | Mobile | 3D>`
- **Tenancy Model:** `<single-tenant | pool-rls | bridge-schema | silo-db>`
- **Primary Maintainer / Owner:** `<TEAM_OR_ROLE>`

## 2. Locked Stack Decisions
- **Runtime / Framework:** `<e.g., Node 22 + Express 5 | Next.js 15 | PHP 8.3 + Laravel | Expo SDK 52>`
- **Database(s):** `<PostgreSQL 16 | MySQL 8.4 | MongoDB 7 | Redis 7>`
- **Validation / Contracts:** `<Zod | OpenAPI 3.1 | FormRequest>`
- **Auth Mechanism:** `<HttpOnly session | OIDC/OAuth 2.1 + PKCE | Ed25519 JWT + refresh rotation>`
- **Testing Stack:** `<Vitest | Playwright | PHPUnit/Pest | RNTL/Maestro>`

## 3. Repository Boundaries
- **Entrypoints:** `<paths>`
- **Domain Modules:** `<paths>`
- **Persistence / Migrations:** `<paths>`
- **External Integrations:** `<Stripe / Razorpay / S3 / SES / etc.>`

## 4. Non-Negotiable Invariants
- `<Invariant 1 — e.g., money stored in integer minor units (INR/USD)>`
- `<Invariant 2 — e.g., every tenant query executes inside set_config('app.current_tenant_id', ...)>`
- `<Invariant 3 — e.g., issued invoices are immutable; reversals require credit notes>`

## 5. Known Constraints & Deferred Debt
- `<Constraint / ADR link / ticket ID>`
