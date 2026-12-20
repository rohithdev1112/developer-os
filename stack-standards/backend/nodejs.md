# Node.js Stack Standard

> **Authority:** Inherits [base-contract.md](../../.ai/standards/base-contract.md), [Standards Index](../../.ai/standards/README.md), and [AGENTS.md](../../AGENTS.md).  
> **Scope:** Node.js 22 LTS+ production runtimes, workers, and strict TypeScript backend services.  
> **Canonical Refs:** [nodejs.md](../../.ai/backend/nodejs.md) · [file-structure.md](../../.ai/backend/file-structure.md) · [config.md](../../.ai/backend/config.md) · [logging.md](../../.ai/backend/logging.md) · [nodejs rule](../../.ai/rules/nodejs.md) · [typescript rule](../../.ai/rules/typescript.md) · [security rule](../../.ai/rules/security.md)

---

## 1. Folder Structure

```text
service/
├── src/
│   ├── app.ts                          # Transport composition root (no network bind)
│   ├── server.ts                       # Process bootstrap, timeouts, signal shutdown
│   ├── worker.ts                       # Queue/outbox worker entrypoint
│   ├── config/
│   │   ├── env.ts                      # Fail-fast schema-validated runtime config
│   │   └── telemetry.ts                # OpenTelemetry SDK bootstrap
│   ├── shared/
│   │   ├── auth/                       # Auth context, session/JWT verification, RBAC
│   │   ├── cache/                      # Redis client, tenant-scoped keys, locks
│   │   ├── db/                         # Pool factory, transaction helper, outbox writer
│   │   ├── errors/                     # Typed AppError hierarchy & problem serializer
│   │   ├── http/                       # Outbound fetch client with timeout & retry
│   │   ├── logging/                    # Pino logger, redaction rules, AsyncLocalStorage
│   │   ├── money/                      # Minor-unit bigint arithmetic & ISO-4217 helpers
│   │   └── storage/                    # Object-storage signed URL adapter
│   └── modules/
│       └── <domain>/
│           ├── index.ts                # Sole public module facade
│           ├── <domain>.routes.ts      # Transport route wiring
│           ├── <domain>.controller.ts  # Thin HTTP/transport adapter
│           ├── <domain>.schemas.ts     # Boundary validation schemas
│           ├── <domain>.service.ts     # Application use-cases & transactions
│           ├── <domain>.domain.ts      # Pure entities, value objects, invariants
│           ├── <domain>.repository.ts  # Persistence port + SQL adapter
│           ├── <domain>.events.ts      # Versioned outbox/domain event contracts
│           └── __tests__/              # Unit + integration specs
├── migrations/                         # Reversible expand-contract SQL migrations
├── tests/
│   ├── setup/                          # Ephemeral DB/Redis fixtures
│   ├── security/                       # Cross-tenant & authz regression suites
│   └── contracts/                      # Schema / OpenAPI contract tests
├── Dockerfile                          # Multi-stage non-root distroless/alpine image
├── .nvmrc                              # Pinned active LTS major
├── package.json                        # engines.node + packageManager + locked scripts
└── tsconfig.json                       # Strict compiler baseline
```

- Services `MUST` organize by bounded domain context (vertical slice), not flat global technical folders.
- Cross-module imports `MUST` target only the sibling module's public `index.ts` facade or asynchronous events.
- `*.domain.ts` files `MUST NOT` import I/O frameworks, database drivers, HTTP objects, or `process.env`.

---

## 2. Naming Convention

| Artifact | Convention | Example Pattern |
|---|---|---|
| Files & directories | `kebab-case` with role suffix | `invoices.service.ts`, `token-store.ts` |
| Classes, types, interfaces, enums | `PascalCase` (no `I` prefix on interfaces) | `InvoiceRepository`, `TenantContext` |
| Functions, variables, methods | `camelCase` (verbs for actions) | `issueInvoice`, `buildTenantKey` |
| Module-level constants & env keys | `SCREAMING_SNAKE_CASE` | `MAX_PAGE_SIZE`, `DATABASE_URL` |
| Boolean flags & predicates | `is` / `has` / `can` / `should` prefix | `isDraining`, `hasActiveMembership` |
| Event names | Past-tense `domain.entity.action.vN` | `billing.invoice.issued.v1` |
| Test files | Co-located `*.unit.test.ts`, `*.int.test.ts` | `invoices.service.unit.test.ts` |

- Node built-in modules `MUST` use the `node:` protocol specifier (see [naming.md](../../.ai/standards/naming.md)).
- Module format `MUST` default to native ESM with explicit relative extensions when required by `NodeNext`.

---

## 3. Architecture

```text
Entrypoint (server.ts / worker.ts)
  -> Config (validated env) + Telemetry + Shutdown Coordinator
  -> Transport Adapter (HTTP / Queue Consumer)
  -> Application Service (authz, idempotency, transaction boundary)
  -> Pure Domain Model (invariants, state transitions, money math)
  -> Outbound Ports (Repository, Cache, Mailer, Storage, Outbox)
```

- **Runtime baseline:** Services `MUST` pin Node.js 22 LTS (or newer active LTS) across `.nvmrc`, `engines.node`, CI, and digest-pinned container base images.
- **Strict TypeScript:** Projects `MUST` enable `strict`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`, `noImplicitOverride`, `noPropertyAccessFromIndexSignature`, and `isolatedModules`.
- **Single-responsibility entrypoints:** Process bootstrap (`server.ts` / `worker.ts`) `MUST` stay separated from app/consumer composition (`app.ts`) so tests run in-process without binding OS ports.
- **Request-scoped context:** Per-request metadata (`requestId`, `tenantId`, `userId`, trace span) `MUST` propagate via `AsyncLocalStorage`, never module-level mutable variables.
- **Graceful shutdown:** Processes `MUST` trap `SIGTERM` and `SIGINT`, flip readiness to `503` immediately, stop accepting new work, drain in-flight operations within a bounded deadline, close DB/cache pools cleanly, and force-exit non-zero on timeout.
- **Fatal error policy:** `unhandledRejection` and `uncaughtException` handlers `MUST` log structured fatal telemetry and trigger controlled shutdown so the orchestrator replaces the process cleanly.
- **Health probe split:** Liveness `MUST` check only process/event-loop responsiveness; readiness `MUST` fail on draining state or unreachable critical dependencies (with short timeout).

Cross-references: [service-layer.md](../../.ai/backend/service-layer.md) · [repository-pattern.md](../../.ai/backend/repository-pattern.md) · [background-jobs.md](../../.ai/backend/background-jobs.md) · [queues.md](../../.ai/backend/queues.md) · [error-handling.md](../../.ai/backend/error-handling.md)

---

## 4. Security Rules

- Processes `MUST` run as a non-root user inside containers with a read-only root filesystem, dropped Linux capabilities, and no unnecessary OS packages.
- Code `MUST NOT` invoke `eval`, `new Function`, dynamic module loading from untrusted input, or shell-interpolated subprocess execution; if binary execution is mandatory, use argument-array execution with shell disabled and strict allow-listed paths.
- Every external input (env vars, HTTP bodies/headers/query, queue messages, webhook payloads, file metadata) `MUST` be parsed via explicit strict schemas before use; `any` and unsafe casts are forbidden.
- Passwords `MUST` use async Argon2id (or bcrypt cost >= 12); tokens and HMAC signatures `MUST` be compared in constant time; CSPRNG APIs `MUST` back all identifiers/tokens with security significance.
- Outbound HTTP requests to user-supplied or dynamic URLs `MUST` enforce SSRF protections (scheme allow-list, DNS/IP private-range block, redirect caps) per [ssrf.md](../../.ai/security/ssrf.md).
- Secrets `MUST` be loaded exclusively from environment/vault injection and redacted from all logs, error payloads, and telemetry spans per [secrets.md](../../.ai/security/secrets.md) and [logging.md](../../.ai/security/logging.md).
- Dependencies `MUST` be lockfile-pinned, audited in CI (blocking critical/high production vulnerabilities), and monitored for supply-chain provenance per [supply-chain.md](../../.ai/security/supply-chain.md).
- Multi-tenant operations `MUST` bind `tenantId` from verified server-side auth context into every DB query, cache key, storage path, and queue job per [multi-tenant-isolation.md](../../.ai/security/multi-tenant-isolation.md).

Cross-references: [owasp-top10.md](../../.ai/security/owasp-top10.md) · [owasp-api-top10.md](../../.ai/security/owasp-api-top10.md) · [cryptography.md](../../.ai/security/cryptography.md) · [passwords.md](../../.ai/security/passwords.md)

---

## 5. Performance Rules

- Handlers `MUST NOT` execute synchronous filesystem, compression, crypto, or unbounded JSON parsing on the event loop; use async APIs and offload CPU-heavy work (PDFs, images, large CSVs) to worker threads or background queues.
- Event Loop Utilization and p99 event-loop delay `MUST` be instrumented; alert thresholds `SHOULD` trigger when lag exceeds 50 ms.
- Outbound `fetch` and SDK calls `MUST` enforce explicit abort timeouts, bounded connection pooling, and retry-with-jitter only on idempotent operations.
- Unbounded `Promise.all` over dynamic collections is `MUST NOT`; apply explicit concurrency limits or batched iteration.
- Large uploads, downloads, and exports `MUST` use streaming pipelines with backpressure instead of buffering entire payloads in heap memory.
- In-process caches `MUST` be bounded (max entries + TTL) via LRU eviction; never use unbounded `Map` or plain objects as caches.
- Container memory sizing `MUST` set `--max-old-space-size` to roughly 75-80% of the container limit so V8 GC triggers prior to OOM kill.
- Server HTTP `keepAliveTimeout` `MUST` exceed upstream load balancer idle timeout, and `headersTimeout` `MUST` exceed `keepAliveTimeout`.

Cross-references: [performance rule](../../.ai/rules/performance.md) · [caching.md](../../.ai/backend/caching.md) · [connection-pooling.md](../../.ai/database/connection-pooling.md)

---

## 6. Testing Rules

- Domain invariants, money math, state machines, and validators `MUST` have fast deterministic unit tests using injected clocks and fakes (zero network or DB).
- Application services and repositories `MUST` have integration tests against real containerized PostgreSQL/MySQL/Redis matching production versions.
- Security suites `MUST` verify cross-tenant isolation (Tenant A cannot read/mutate Tenant B resources), privilege denial, expired/revoked tokens, and malformed input rejection.
- Graceful shutdown, readiness draining, retry/idempotency deduplication, and timeout behavior `MUST` be covered for critical flows.
- Floating promises, skipped/focused tests, and non-deterministic timers/randomness `MUST` fail CI.
- Coverage gates `SHOULD` focus on branch coverage of domain, authz, and billing paths rather than vanity line counts.

Cross-references: [testing.md](../../.ai/backend/testing.md) · [testing-standards.md](../../.ai/standards/testing-standards.md) · [testing rule](../../.ai/rules/testing.md)

---

## 7. Code Review Checklist

- [ ] No new `any`, unsafe type assertion, floating promise, or undocumented suppression comment.
- [ ] Bounded-context boundaries respected; zero deep cross-module imports or circular dependencies.
- [ ] Zero synchronous I/O/crypto/CPU-blocking calls on request threads.
- [ ] Every outbound call has an explicit timeout, bounded concurrency, and safe error handling.
- [ ] Graceful shutdown drains server, workers, DB pools, and cache connections; health probes remain split.
- [ ] Logs are structured JSON with correlation IDs and redact secrets, tokens, passwords, and PII.
- [ ] Financial math uses integer minor units or fixed-precision decimals, never IEEE-754 floats.
- [ ] Multi-tenant scope enforced on every query, cache key, storage key, and job payload.
- [ ] Unit, integration, and negative authz tests cover changed behavior.

---

## 8. Common Mistakes

| Mistake | Impact | Required Prevention |
|---|---|---|
| Checking DB connectivity inside `/healthz` liveness | Brief DB blip triggers cascading pod restart storm | Keep `/healthz` process-only; put DB checks on `/readyz` |
| `keepAliveTimeout` shorter than ALB/proxy idle timeout | Intermittent `502 Bad Gateway` under load | Set `keepAliveTimeout` > LB idle timeout and `headersTimeout` higher |
| Unbounded `Promise.all` on user/batch arrays | Pool exhaustion, upstream 429s, OOM crash | Enforce concurrency cap or chunked batch execution |
| Calling sync crypto/fs/zlib inside HTTP requests | Event-loop stall collapses latency across all tenants | Mandate async APIs or worker-thread/queue offloading |
| Module-level mutable request state | Cross-tenant data leak under concurrent requests | Use `AsyncLocalStorage` exclusively for request context |
| Swallowing promise rejections or exiting without drain | Lost in-flight writes and duplicate client retries | Centralize rejection handling + ordered `SIGTERM` drain |
| Buffering large CSV/file exports into RAM | Pod OOM kills and GC thrashing | Stream end-to-end with backpressure |

---

## 9. AI Instructions

1. `MUST` read the target module, `package.json`, `tsconfig.json`, and `../../.ai/backend/nodejs.md` before modifying runtime or service code.
2. `MUST` treat this standard, `../../.ai/rules/nodejs.md`, and `../../.ai/security/owasp-top10.md` as blocking gates during generation and review.
3. `MUST NOT` invent npm packages, Node flags, env variables, or API signatures without verifying the lockfile and workspace.
4. `MUST` enforce explicit Zod/schema validation, `AbortSignal` timeouts, structured error types, and tenant scoping on the first pass.
5. `MUST` emit minimal, modular diffs strictly within the requested bounded context; never mix opportunistic refactors.
6. `MUST` verify changes with lint, typecheck, test, and build commands and report exact outcomes and unverified gaps.

---

## 10. Production Checklist

- [ ] Node.js active LTS pinned in `.nvmrc`, `engines.node`, CI, and digest-pinned container image.
- [ ] Container executes as non-root user with read-only rootfs, dropped capabilities, and memory limits paired with `--max-old-space-size`.
- [ ] `/healthz` and `/readyz` wired to orchestrator probes with tested draining behavior on `SIGTERM`.
- [ ] HTTP `keepAliveTimeout`, `headersTimeout`, and `requestTimeout` aligned with ingress/load balancer timeouts.
- [ ] OpenTelemetry traces, metrics (ELU, event-loop lag, pool saturation, heap), and redacted JSON logs shipping to observability backend.
- [ ] Lockfile audited with zero unwaived critical/high production advisories.
- [ ] Environment schema verified in staging and production; secrets sourced strictly from vault/secret manager.
- [ ] Rollback procedure and database expand-contract compatibility confirmed prior to deploy.
