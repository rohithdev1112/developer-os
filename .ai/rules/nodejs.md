# Rule: Node.js Runtime Standards (Node 22 LTS+)

> **Scope:** Backend services, workers, cron jobs, CLIs, and BFF servers running on Node.js.  
> **Companion:** [../backend/nodejs.md](../backend/nodejs.md), [express.md](./express.md), [security.md](./security.md), [performance.md](./performance.md).

---

## 1. Runtime & Process Discipline (`MUST`)

- **Validate environment on boot:** Parse `process.env` once in `src/config/env.ts` using Zod. Freeze and export the typed config object. Never read `process.env.*` directly inside services or domain code.
- **Graceful shutdown:** Handle `SIGTERM` and `SIGINT`: stop accepting new connections/jobs, wait for in-flight requests/transactions up to a bounded deadline (e.g., 10–25s), close DB/Redis/queue pools, flush logs/telemetry, then exit `0` (or `1` on forced timeout).
- **Unhandled failures:** Register `unhandledRejection` and `uncaughtException` handlers to log fatal structured JSON and exit non-zero so the orchestrator restarts a clean process — never keep serving from corrupted memory.
- **Keep the event loop unblocked:** Never run CPU-heavy tasks (large PDF/ZIP generation, image processing, bcrypt with excessive cost, giant JSON parses/sorts, ReDoS regexes) on the main thread; offload to `worker_threads`, child processes, or async background workers.
- **Run as non-root in containers** with `NODE_ENV=production` and explicit memory limits (`--max-old-space-size`).

---

## 2. DO / DON'T Matrix

| Area | DO | DON'T |
|---|---|---|
| Streams & large I/O | Use `node:stream/promises` (`pipeline`) with backpressure | Buffer multi-hundred-MB uploads/exports fully in RAM |
| Child processes | `execFile(bin, args, { shell: false, timeout })` | `exec("cmd " + input)` (command injection!) |
| Outbound HTTP | Pass `AbortSignal.timeout(ms)` and cap response size | Call `fetch()` without timeout or retry forever |
| Concurrency | Bound fan-out (`p-limit` / semaphore, pool max) | Unbounded `Promise.all(10000Items.map(...))` |
| Crypto | `node:crypto` (`randomBytes`, `timingSafeEqual`, `scrypt`/Argon2id) | `Math.random()`, SHA-256 for passwords, `===` on HMACs |
| Logging | Structured JSON (`pino`) with `requestId`/`traceId` and redaction | `console.log` / interpolating PII or request bodies |
| FS paths | Resolve and verify `resolved.startsWith(baseDir + path.sep)` | `path.join(baseDir, userInput)` (path traversal!) |

---

## 3. Canonical Startup & Shutdown Pattern

```ts
import { createServer } from "node:http";
import type { Express } from "express";
import { logger } from "./logger.js";

export function startServer(app: Express, port: number, closeResources: () => Promise<void>) {
  const server = createServer(app);
  server.headersTimeout = 65_000;
  server.keepAliveTimeout = 60_000;
  server.requestTimeout = 30_000;

  let shuttingDown = false;
  const shutdown = async (signal: NodeJS.Signals) => {
    if (shuttingDown) return;
    shuttingDown = true;
    logger.info({ signal }, "Graceful shutdown initiated");

    const forceTimer = setTimeout(() => {
      logger.error("Forced exit after shutdown deadline");
      process.exit(1);
    }, 15_000);
    forceTimer.unref();

    server.close(async (err) => {
      try {
        await closeResources();
        clearTimeout(forceTimer);
        if (err) {
          logger.error({ err }, "Error closing HTTP server");
          process.exit(1);
        }
        process.exit(0);
      } catch (closeErr) {
        logger.error({ err: closeErr }, "Error closing dependencies");
        process.exit(1);
      }
    });
  };

  process.on("SIGTERM", () => void shutdown("SIGTERM"));
  process.on("SIGINT", () => void shutdown("SIGINT"));

  server.listen(port, () => {
    logger.info({ port }, "HTTP server listening");
  });
  return server;
}
```

---

## 4. Verification Gate
- Boot fails immediately with clear schema error when a required env var is missing or malformed.
- Load/soak check confirms zero unbounded memory growth, event-loop lag stays well under SLA, and `SIGTERM` drains in-flight requests cleanly.
