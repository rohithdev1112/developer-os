# Memory: Cross-Stack Engineering Conventions

> **Purpose:** Fast reference sheet consolidating recurring formatting, data representation, API, and workflow conventions so agents stay consistent across languages without re-reading five guides.

---

## 1. Data & Format Conventions

| Concept | Canonical Format | Example |
|---|---|---|
| Timestamps (API / JSON / logs) | UTC ISO-8601 with `Z` | `"2026-12-20T06:52:51.000Z"` |
| Calendar dates (no time) | ISO-8601 date string (`DATE`) | `"2026-12-20"` (never timezone-shift birthdays/due dates!) |
| Currency code | ISO-4217 uppercase 3-letter | `"USD"`, `"EUR"`, `"INR"`, `"GBP"` |
| Money wire representation | Integer minor units + explicit currency object | `{ "amountMinor": 12500, "currency": "USD" }` |
| Country / Language | ISO-3166-1 alpha-2 / BCP-47 | `"US"`, `"IN"`, `"en-US"` |
| Tax / discount rates | Basis points (`int`) or decimal string | `1800` bps (`18.00%`) or `"0.1800"` |
| Entity IDs (external) | Prefixed opaque ID or UUIDv7 | `"inv_01J9Z4K..."` or `"0193a8..."` |
| Correlation ID header | `X-Request-Id` / W3C `traceparent` | Propagated across HTTP → queue → logs |
| Error payload | RFC 9457 `application/problem+json` | `{ type, title, status, detail, code, traceId }` |

---

## 2. Folder Organization Convention (Feature-Modular)

```text
src/
├── config/            # Validated env, constants, feature flags
├── shared/            # Truly cross-cutting: logger, errors, clock, money, crypto, db pool
├── middleware/        # HTTP auth, RBAC, rate-limit, request-id, validation, error handler
└── modules/
    └── billing/
        ├── domain/        # Entities, value objects, domain errors, pure rules
        ├── application/   # Use cases/services, DTOs, port interfaces
        ├── infrastructure/# SQL/Mongo/PDO repositories, payment gateway adapters
        ├── presentation/  # Express routers / controllers / Next Server Actions / Zod schemas
        └── __tests__/     # Unit & integration tests colocated with the module
```

---

## 3. Code Comment & Docstring Convention

- **Public module contracts & exported services:** Brief JSDoc/PHPDoc stating invariants, thrown domain errors, side effects, and idempotency guarantees.
- **Inline comments:** Only for *why* (concurrency race prevention, regulatory rule, upstream library bug, non-obvious complexity tradeoff).
- **Avoid banner art, author tags, and changelog comments** — Git blame/history owns that metadata.

---

## 4. Environment Variable Convention

- Group prefixes clearly: `APP_`, `DB_`, `REDIS_`, `AUTH_`, `S3_`, `SMTP_`, `STRIPE_`, `OTEL_`.
- Always maintain an up-to-date `.env.example` containing **placeholder descriptions only** (zero real secrets or working sandbox keys).
- Separate public browser/mobile keys explicitly (`NEXT_PUBLIC_`, `VITE_`, `EXPO_PUBLIC_`) and audit them in code review.
