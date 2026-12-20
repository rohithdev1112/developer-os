# Memory: Forbidden Patterns (Zero Tolerance)

> **Purpose:** Instant-rejection anti-patterns for code reviews and AI generation. Finding any pattern below in production code is a **BLOCKER**.

---

## 1. Security Blockers

| # | Forbidden Pattern | Required Replacement |
|---|---|---|
| S1 | SQL / shell / LDAP string interpolation with user input | Parameterized queries / `execFile(bin, args, { shell: false })` |
| S2 | Passing `req.body` or `req.query` raw into MongoDB filters | Zod-validated scalar fields; strip `$`-prefixed keys |
| S3 | Mass assignment (`.create(req.body)`, `Model::create($request->all())`) | Explicit allowlisted DTO / `$request->validated()` + `$fillable` |
| S4 | Missing server-side authz or missing `tenantId` scope on single-record read/write | Verify session + RBAC/ABAC + `tenantId` + ownership every time |
| S5 | Trusting client-sent `role`, `tenantId`, `userId`, `price`, `tax`, `total`, `isAdmin` | Derive identity from session; recompute totals from authoritative DB |
| S6 | Storing JWTs/sessions/tokens in `localStorage`, `sessionStorage`, or RN `AsyncStorage` | `HttpOnly; Secure; SameSite` cookies (web); Keychain/Keystore (mobile) |
| S7 | Weak password hashing (MD5, SHA1, SHA256, plaintext) or `Math.random()` for secrets | Argon2id (or bcrypt cost >= 12); `crypto.randomBytes` / CSPRNG |
| S8 | `dangerouslySetInnerHTML`, `innerHTML`, `{!! $untrusted !!}`, `eval`, `new Function` | Safe escaping / React JSX / strict `DOMPurify` allowlist only if required |
| S9 | Accepting JWT `alg: none` or skipping `iss`/`aud`/`exp` verification | Explicit algorithm allowlist + full claim verification |
| S10 | CORS `*` combined with `credentials: true` or blind `Origin` reflection | Explicit trusted origin allowlist |
| S11 | Disabling TLS checks (`NODE_TLS_REJECT_UNAUTHORIZED=0`, `verify => false`) | Fix CA bundle / cert chain; never disable TLS |
| S12 | Hard-coded secrets, `.env` committed, private tokens in `NEXT_PUBLIC_*`/`EXPO_PUBLIC_*` | Environment/vault injection; rotate any leaked secret immediately |
| S13 | Unrestricted server-side URL fetch (SSRF) or unverified webhook HMAC | DNS/IP blocklist + timeouts; raw-body HMAC + timestamp replay check |
| S14 | Serving uploaded files by user filename from public web root | Magic-byte check + random UUID key + private storage + `nosniff` |

---

## 2. Correctness, Data & Financial Blockers

| # | Forbidden Pattern | Required Replacement |
|---|---|---|
| D1 | Floating-point (`float`/`double`/`number` decimals) for money, tax, discounts, ledger | Integer minor units (`BIGINT`) or fixed-precision `NUMERIC`/`DECIMAL` |
| D2 | Mutating or deleting posted financial/ledger/invoice records | Immutable append-only entries + compensating reversal entries |
| D3 | Unbalanced double-entry postings or partial writes outside a DB transaction | Single ACID transaction asserting `debits === credits` |
| D4 | Calling external HTTP/email/payment APIs inside an open DB transaction | Transactional outbox + async worker with idempotency key |
| D5 | Destructive single-step schema drops/renames against live production traffic | Expand-Contract zero-downtime migrations |
| D6 | Unbounded `SELECT *`, unpaginated list APIs, or N+1 queries inside loops | Explicit columns, max-capped cursor pagination, joins/batching |

---

## 3. Code Quality, UX & Operational Blockers

| # | Forbidden Pattern | Required Replacement |
|---|---|---|
| Q1 | `any`, `@ts-ignore`, `catch {}`, `catch (e) { console.log(e); }`, floating promises | `unknown` + narrowing, `@ts-expect-error` w/ ticket, typed handling |
| Q2 | Returning `200 OK` on API errors or leaking stack traces / SQL text to clients | RFC 9457 Problem Details with proper `4xx`/`5xx` + `traceId` |
| Q3 | `useEffect` data fetching or `setState` inside R3F `useFrame` | Server Components / TanStack Query; direct ref mutation in `useFrame` |
| Q4 | Un-disposed Three.js geometries/materials/textures or unbounded DPR | Explicit `.dispose()` cleanup, `dpr={[1, 2]}`, ErrorBoundary fallback |
| Q5 | Shipping `--no-verify`, committing `dist/`/`.next/`/`vendor/`, or `git push --force` | Fix hook failures, respect `.gitignore`, protect shared branches |
| Q6 | Leaving debug `console.log`/`var_dump`, commented-out dead code, or stub handlers | Clean removal or tracked `TODO(TICKET-ID)` for non-critical items |
| Q7 | Animating layout properties (`width`/`height`/`top`/`left`) or ignoring reduced motion | GPU-composited `transform`/`opacity` + `prefers-reduced-motion` |
| Q8 | Mocking the DB in repository tests or substituting SQLite for PostgreSQL features | Real DB engine via Testcontainers / Docker Compose CI service |
