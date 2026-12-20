# Windsurf Stack Rules

Load only matching `.ai/contexts/*.md` and `.ai/rules/*.md` for the active repository:

- **React / Next.js:** Server Components default, `'use client'` leaf nodes, `import 'server-only'`, DAL authz, 4 UI states, WCAG 2.2 AA, Emilkowalski GPU-composited motion (`transform`/`opacity`), `prefers-reduced-motion`.
- **Node.js / Express:** Node 22 LTS, Zod `.strict()`, RFC 9457 errors, Pino JSON logging, keyset pagination, `Idempotency-Key`, graceful `SIGTERM`.
- **PHP 8.3+ / Laravel:** `declare(strict_types=1);`, PER-CS 2.0, readonly DTOs, `Model::shouldBeStrict()`, PHPStan max, Pest/PHPUnit on PG/MySQL parity.
- **Databases:** PG 16/17 (`RLS`, `CONCURRENTLY`), MySQL 8.x (`utf8mb4`, `BINARY(16)`, online DDL), MongoDB 7+ (`$jsonSchema`, ESR indexes), Redis 7+ (tenant-prefixed keys, isolated eviction policies).
- **React Native:** Expo SDK 52+ / Bare CLI, `SecureStore`, `FlashList`, Reanimated UI thread, safe areas, offline SQLite outbox.
- **Three.js / R3F:** Lazy SSR-off `<Canvas>`, non-WebGL fallback, `webglcontextlost`, `dpr={[1, 2]}`, zero allocation in `useFrame`, full GPU disposal, GLB/Draco/KTX2.
