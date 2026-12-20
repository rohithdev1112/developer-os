# GitHub Copilot Repository Instructions

> Mirror of [AGENTS.md](../AGENTS.md) and [COPILOT.md](../COPILOT.md). Apply these rules to every code completion, chat response, edit session, and pull request review.

## Core Engineering Standards

- **Read before editing.** Match existing module boundaries, naming, formatting, and error-handling conventions.
- **Minimal, surgical changes.** Do not mix unrelated refactors, formatting churn, or speculative features into a task.
- **Strict typing.** TypeScript uses `strict: true`, `noUncheckedIndexedAccess`, and `exactOptionalPropertyTypes`. PHP 8.3+ files start with `declare(strict_types=1);` with native parameter, return, and property types. No `any`, no unexplained `@ts-ignore`, no empty `catch {}`, no floating promises.
- **Validate at boundaries.** Parse external inputs (HTTP bodies, queries, params, webhooks, environment variables, queue payloads, uploaded files) with explicit schemas (Zod, Valibot, FormRequest, or typed DTO validators).
- **Clean Architecture & SOLID.** Keep domain logic independent of HTTP transport, ORM internals, framework globals, and UI rendering.

## Security (Zero Exceptions)

- **Parameterized queries only.** Never interpolate untrusted values into SQL, NoSQL filters, shell commands, or templates.
- **Server-side authorization on every mutation and private read.** Enforce RBAC/ABAC, tenant scope, and object ownership (prevent BOLA/IDOR).
- **Multi-tenant isolation.** Scope every query, cache key, storage path, and queue payload by verified server-side tenant context. Never trust client-supplied `tenantId`, `userId`, `role`, or `price`.
- **Financial correctness.** Store and calculate currency, tax, discount, and ledger amounts in integer minor units or fixed-precision `NUMERIC`/`DECIMAL` — never floating point. Require idempotency keys on mutating payment/invoice endpoints.
- **Secrets & tokens.** Never commit secrets, keys, tokens, or connection strings. Never store JWTs or session tokens in `localStorage` or unencrypted mobile `AsyncStorage`.
- **Safe output.** Never pass untrusted content to `dangerouslySetInnerHTML`, `innerHTML`, `eval`, or shell calls. Emit RFC 9457 Problem Details without stack traces, table names, or raw SQL errors.

## Stack-Specific Rules

- **React / Next.js:** Default to Server Components; add `'use client'` only for interactivity, hooks, or browser APIs. Re-check authentication and authorization inside every Server Action and Route Handler. Never expose secrets with `NEXT_PUBLIC_`. Handle loading, empty, error, and success states.
- **Node.js / Express:** Keep controllers thin, services cohesive, and data access behind repository interfaces. Use structured JSON logging (e.g., Pino) with secret/PII redaction and correlation IDs.
- **PHP (8.3+ / Laravel):** Follow PSR-12 / PER-CS 2.0, readonly DTOs, constructor property promotion, and PDO prepared statements with `PDO::ATTR_EMULATE_PREPARES => false`.
- **Databases:** Explicit column lists (no unbounded `SELECT *`), foreign-key and tenant indexes, reversible expand-contract migrations, and DB-level constraints (`NOT NULL`, `UNIQUE`, `FOREIGN KEY`, `CHECK`).
- **React Native:** Use safe-area insets, keyboard avoidance, `FlashList`/`FlatList` virtualization, `SecureStore`/`Keychain` for secrets, and accessible roles/labels.
- **Three.js / R3F:** Dispose geometries, materials, and textures on unmount; cap DPR (`[1, 2]`); avoid allocations in `useFrame`; provide non-WebGL fallbacks.
- **Docker & GitHub Actions:** Multi-stage non-root images with healthchecks, no hardcoded secrets, least-privilege workflow `permissions:`, no `curl | bash`, and no untrusted expression interpolation in shell `run:` blocks.

## PR Review Priorities

1. **Security:** Auth/authz, tenant isolation, injection, XSS/CSRF/SSRF, secret exposure, mass assignment, supply-chain risk.
2. **Correctness:** Nullability, race conditions, idempotency, transaction boundaries, money rounding, error handling.
3. **Database & Performance:** N+1 queries, missing indexes, unbounded fetches, re-render loops, memory/GPU leaks.
4. **Maintainability & Tests:** Architecture boundary violations, dead code, missing regression/authz tests.
5. Report actionable findings with severity, file/line, failure scenario, and exact fix.
