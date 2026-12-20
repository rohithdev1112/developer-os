# COPILOT.md — GitHub Copilot Engineering Adapter

> **Single Source of Truth:** [AGENTS.md](./AGENTS.md). Mirror condensed workspace instructions in [.github/copilot-instructions.md](./.github/copilot-instructions.md) so GitHub Copilot Chat, Edits, Agent Mode, and PR Review enforce identical standards automatically.

---

## 1. Copilot Usage Model

| Surface | Primary Use | Grounding Files |
|---|---|---|
| Inline completions | Idiomatic typed code, DTOs, pure helpers, SQL parameters | Open adjacent files + `tsconfig.base.json` / `.editorconfig` |
| Copilot Chat | Root-cause analysis, test cases, query tuning, security review | `#file:AGENTS.md`, relevant `.ai/rules/*.md`, target source |
| Copilot Edits / Agent Mode | Bounded multi-file features, refactors, migrations | Explicit scope + `.ai/workflows/new-feature.md` + verification cmd |
| Copilot PR Review | First-pass defect/security detection | `.github/copilot-instructions.md`, `.ai/reviews/pr-review.md` |

---

## 2. Hard Rules for Generated Code

- **TypeScript:** Strict mode, explicit return types on exported functions, Zod schemas at runtime boundaries, no `any`, no non-null assertions `!` without proof.
- **React / Next.js:** Server Components by default; `'use client'` only for interactivity/hooks/browser APIs; server-side auth checks in Server Actions & Route Handlers; no sensitive env vars with `NEXT_PUBLIC_`.
- **Node.js / Express:** Thin controllers, pure services, repository interfaces, centralized error middleware emitting RFC 9457 JSON, Pino structured logging with redaction.
- **PHP (8.3+):** `declare(strict_types=1);`, PSR-12 / PER-CS 2.0, readonly DTOs, constructor promotion, PDO prepared statements (`EMULATE_PREPARES => false`), explicit return types.
- **SQL (PostgreSQL / MySQL):** Parameterized queries only, explicit column lists (never `SELECT *`), tenant filters on every multi-tenant query, `NUMERIC`/`DECIMAL` for money.
- **MongoDB:** Schema validation (Mongoose/Zod), explicit projections, disallow raw `req.body` filter injection (`$where`, `$ne`, `$regex` ReDoS), compound indexes matching query prefixes.
- **React Native:** SafeAreaView/insets, FlashList/FlatList virtualization, SecureStore/Keychain for tokens, typed navigation params, accessible roles/labels.
- **Three.js / R3F:** Dispose GPU resources on unmount, cap `dpr={[1, 2]}`, use `instancedMesh` for repeated geometry, never allocate objects inside `useFrame`.

---

## 3. Code Review Instructions

When reviewing PRs:
1. Check security first: auth/authz, tenant isolation, injection, XSS/CSRF/SSRF, secret exposure, mass assignment.
2. Check correctness & edge cases: nullability, concurrency/races, idempotency, transaction boundaries, money rounding.
3. Check database & performance: N+1 queries, missing indexes, unbounded fetches, React re-render cascades, memory/GPU leaks.
4. Check maintainability: Clean Architecture boundary violations, SOLID violations, dead code, missing tests.
5. Output actionable inline comments citing risk and exact fix — no vague praise or style bike-shedding handled by linters.
