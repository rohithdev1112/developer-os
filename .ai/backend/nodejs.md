# Node.js Production Runtime Engineering Standard

> **Scope:** Node.js 22 LTS+ backend runtime, strict TypeScript configuration, event-loop hygiene, graceful shutdown, security flags, and container execution.  
> **Companion Specs:** [express.md](./express.md) · [config.md](./config.md) · [logging.md](./logging.md) · [error-handling.md](./error-handling.md)

---

## 1. Runtime & Strict TypeScript Baseline

- Pin **Node.js 22 LTS** (active LTS) via `.nvmrc`, `engines.node` in `package.json`, and exact digest-pinned Docker base images (`node:22-alpine` / distroless).
- Prefer native ESM (`"type": "module"`) and `node:` protocol imports (`import { randomUUID } from 'node:crypto'`).
- Mandatory `tsconfig.json` strictness:
  ```json
  {
    "compilerOptions": {
      "target": "ES2023",
      "module": "NodeNext",
      "moduleResolution": "NodeNext",
      "strict": true,
      "noUncheckedIndexedAccess": true,
      "exactOptionalPropertyTypes": true,
      "noImplicitOverride": true,
      "noPropertyAccessFromIndexSignature": true,
      "isolatedModules": true,
      "skipLibCheck": false
    }
  }
  ```
- **Zero `any`**, zero floating promises (`@typescript-eslint/no-floating-promises`), zero unsafe `as` casts on external input (use Zod).

---

## 2. Event-Loop Protection & Concurrency Hygiene

The single Node.js event loop handles all concurrent I/O — blocking it for even 200 ms collapses latency across every tenant.

- **Never** run synchronous crypto/fs/zlib/JSON-mega-parse on request threads:
  - Use async `crypto.scrypt` / native async Argon2id, `fs/promises`, streaming `zlib`, and bounded payload limits.
  - Offload heavy CPU tasks (PDF generation, image transforms, CSV parsing of large files) to **background workers** or `worker_threads` pools with bounded concurrency.
- **Avoid `Promise.all` on unbounded arrays.** Use `p-limit` (or batched loops) to bound concurrency against databases and upstream APIs.
- **Always attach timeouts via `AbortSignal.timeout(ms)`** to every `fetch()` and outbound SDK call. Never allow hung sockets to leak file descriptors.
- **Stream large data** (`stream.pipeline`) for uploads/downloads/CSV exports instead of buffering entire files into V8 heap.
- **Monitor Event Loop Utilization (ELU)** and lag (`monitorEventLoopDelay`); alert if p99 lag exceeds `50 ms`.

---

## 3. Graceful Shutdown & Health Probes

Container orchestrators (Kubernetes, ECS, Fly.io) send `SIGTERM` before killing pods. Dropping in-flight DB transactions or HTTP requests causes phantom errors and client retries.

```ts
import type { Server } from 'node:http';
import type { Pool } from 'pg';
import type { Redis } from 'ioredis';
import type { Logger } from './logging/logger.js';

export interface ShutdownDeps {
  readonly server: Server;
  readonly pool: Pool;
  readonly redis: Redis;
  readonly logger: Logger;
  readonly markDraining: () => void;
  readonly timeoutMs?: number;
}

export function registerGracefulShutdown(deps: ShutdownDeps): void {
  let shuttingDown = false;

  const shutdown = async (signal: string, exitCode: number): Promise<void> => {
    if (shuttingDown) return;
    shuttingDown = true;
    deps.markDraining(); // Causes /readyz to return 503 immediately
    deps.logger.info({ signal }, 'Graceful shutdown initiated');

    const forceTimer = setTimeout(() => {
      deps.logger.error('Shutdown timeout exceeded; forcing exit');
      process.exit(1);
    }, deps.timeoutMs ?? 20_000);
    forceTimer.unref();

    try {
      await new Promise<void>((resolve, reject) => {
        deps.server.close((err) => (err ? reject(err) : resolve()));
      });
      await Promise.allSettled([deps.pool.end(), deps.redis.quit()]);
      deps.logger.info('Graceful shutdown completed');
      process.exit(exitCode);
    } catch (err) {
      deps.logger.error({ err }, 'Error during graceful shutdown');
      process.exit(1);
    }
  };

  process.on('SIGTERM', () => void shutdown('SIGTERM', 0));
  process.on('SIGINT', () => void shutdown('SIGINT', 0));
  process.on('unhandledRejection', (reason) => {
    deps.logger.fatal({ err: reason }, 'Unhandled promise rejection');
    void shutdown('unhandledRejection', 1);
  });
  process.on('uncaughtException', (err) => {
    deps.logger.fatal({ err }, 'Uncaught exception');
    void shutdown('uncaughtException', 1);
  });
}
```

### Health Check Separation
- `GET /healthz` (**liveness**): Process is alive & event loop responsive. Never check external DB/Redis here (otherwise a brief DB hiccup causes cascading pod restarts!).
- `GET /readyz` (**readiness**): Returns `503` while draining on `SIGTERM`, or if critical dependencies (PostgreSQL `SELECT 1` with 1s timeout) are unreachable.

---

## 4. Security & Memory Guardrails

- Run container as **non-root user** (`USER node`), read-only root filesystem, drop Linux capabilities (`ALL`).
- **Never** use `eval`, `new Function`, dynamic `require(userInput)`, or shell execution via `child_process.exec`. If spawning a binary is unavoidable, use `execFile` with explicit argv array and `shell: false`.
- Use `AsyncLocalStorage` for per-request context (`requestId`, `tenantId`, `userId`, trace span) — never module-level mutable state.
- Set `--max-old-space-size` explicitly to ~75–80% of container memory limit so V8 GC triggers cleanly before the Linux OOM killer terminates the pod.
- Configure HTTP server timeouts to prevent slow-loris and proxy mismatch 502s:
  - `server.keepAliveTimeout = 65_000` (must be **greater** than load balancer idle timeout, e.g., ALB 60s).
  - `server.headersTimeout = 66_000` (greater than `keepAliveTimeout`).
  - `server.requestTimeout = 30_000`.
- Pin dependencies with committed lockfile; audit via `pnpm audit --prod`, Renovate/Dependabot, and socket/provenance checks.

---

## 5. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Intermittent HTTP 502 behind ALB/Nginx | Set `keepAliveTimeout = 65s` (> LB idle timeout 60s) + `headersTimeout = 66s`. |
| Pod killed mid-request during deploy | Flip `/readyz` to 503 on `SIGTERM`, drain HTTP server, close pool cleanly. |
| Event-loop block from large JSON / regex | Enforce payload limits, safe regexes, worker threads for heavy CPU. |
| Memory leak from unbounded `Map` caches | Use bounded LRU caches (`lru-cache`) with max entries + TTL; monitor heap trend. |
| Hung outbound HTTP call exhausts pool | Pass `AbortSignal.timeout()` to every `fetch` and enable HTTP keep-alive agent caps. |
