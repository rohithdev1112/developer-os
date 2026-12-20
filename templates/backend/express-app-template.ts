import cors from 'cors';
import crypto from 'node:crypto';
import express, { type Express, type Request, type Response, type Router } from 'express';
import rateLimit from 'express-rate-limit';
import helmet from 'helmet';
import type { AppEnv } from './env-schema-template.js';
import { createErrorHandler, NotFoundError, type StructuredLogger } from './error-handler-template.js';

export interface ExpressAppDeps {
  readonly env: AppEnv;
  readonly logger: StructuredLogger;
  readonly apiV1Router: Router;
  readonly checkReadiness: () => Promise<boolean>;
}

/**
 * Hardened Express application factory:
 * - Disables `x-powered-by`
 * - Strict Helmet security headers + HSTS
 * - Explicit CORS origin allowlist (never `*` with credentials)
 * - Request correlation ID (`X-Request-Id`)
 * - Bounded JSON body size
 * - Global rate limiting returning RFC 9457 JSON
 * - Separate liveness (`/healthz`) and readiness (`/readyz`) probes
 */
export function createExpressApp(deps: ExpressAppDeps): Express {
  const { env, logger, apiV1Router, checkReadiness } = deps;
  const allowedOrigins = new Set(env.CORS_ALLOWED_ORIGINS);

  const app = express();
  app.disable('x-powered-by');
  app.set('trust proxy', env.TRUST_PROXY_HOPS);

  // 1. Correlation ID (validate inbound format to prevent log injection)
  app.use((req: Request, res: Response, next) => {
    const inbound = req.header('X-Request-Id')?.trim();
    const requestId =
      inbound !== undefined && /^[A-Za-z0-9_-]{8,64}$/.test(inbound)
        ? inbound
        : crypto.randomUUID();
    req.headers['x-request-id'] = requestId;
    res.setHeader('X-Request-Id', requestId);
    next();
  });

  // 2. Security headers
  app.use(
    helmet({
      contentSecurityPolicy: {
        useDefaults: false,
        directives: {
          defaultSrc: ["'none'"],
          frameAncestors: ["'none'"],
          baseUri: ["'none'"],
        },
      },
      hsts: {
        maxAge: 31_536_000,
        includeSubDomains: true,
        preload: true,
      },
      referrerPolicy: { policy: 'no-referrer' },
      crossOriginResourcePolicy: { policy: 'same-origin' },
    }),
  );

  // 3. Explicit CORS allowlist
  app.use(
    cors({
      origin(origin, callback) {
        if (origin === undefined || allowedOrigins.has(origin)) {
          callback(null, true);
          return;
        }
        callback(null, false);
      },
      credentials: true,
      methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
      allowedHeaders: ['Content-Type', 'Authorization', 'X-Request-Id', 'Idempotency-Key', 'If-Match'],
      maxAge: 600,
    }),
  );

  // 4. Health probes (registered before rate limiter so orchestrators are never throttled)
  app.get('/healthz', (_req: Request, res: Response) => {
    res.status(200).json({ status: 'ok', service: env.SERVICE_NAME });
  });

  app.get('/readyz', async (_req: Request, res: Response) => {
    try {
      const ready = await checkReadiness();
      res.status(ready ? 200 : 503).json({ status: ready ? 'ready' : 'unavailable' });
    } catch {
      res.status(503).json({ status: 'unavailable' });
    }
  });

  // 5. Rate limiting
  app.use(
    rateLimit({
      windowMs: env.RATE_LIMIT_WINDOW_MS,
      limit: env.RATE_LIMIT_MAX_REQUESTS,
      standardHeaders: 'draft-7',
      legacyHeaders: false,
      handler: (req, res) => {
        const requestId = req.header('X-Request-Id') ?? 'unknown';
        res.status(429).type('application/problem+json').json({
          type: 'https://errors.example.com/rate-limited',
          title: 'Too Many Requests',
          status: 429,
          detail: 'Rate limit exceeded. Please retry later.',
          instance: req.originalUrl,
          requestId,
        });
      },
    }),
  );

  // 6. Strict body parser (preserve rawBody only on webhook routes separately)
  app.use(express.json({ limit: env.BODY_SIZE_LIMIT, strict: true }));

  // 7. Versioned API mount
  app.use('/api/v1', apiV1Router);

  // 8. 404 fallback + RFC 9457 global error handler
  app.use((_req, _res, next) => {
    next(new NotFoundError('The requested endpoint does not exist.'));
  });
  app.use(createErrorHandler(logger));

  return app;
}

/**
 * Registers graceful SIGTERM/SIGINT shutdown handlers.
 */
export function registerGracefulShutdown(
  server: { close(cb: (err?: Error) => void): void },
  cleanup: () => Promise<void>,
  logger: StructuredLogger,
  timeoutMs: number,
): void {
  let shuttingDown = false;

  const shutdown = (signal: NodeJS.Signals): void => {
    if (shuttingDown) {
      return;
    }
    shuttingDown = true;

    const timer = setTimeout(() => {
      logger.error('Graceful shutdown timed out; forcing exit', { signal, timeoutMs });
      process.exit(1);
    }, timeoutMs);
    timer.unref();

    server.close((closeErr) => {
      void (async () => {
        try {
          if (closeErr !== undefined) {
            logger.error('HTTP server close error', { signal, error: closeErr.message });
          }
          await cleanup();
          clearTimeout(timer);
          process.exit(closeErr === undefined ? 0 : 1);
        } catch (cleanupErr: unknown) {
          logger.error('Shutdown cleanup failed', {
            signal,
            error: cleanupErr instanceof Error ? cleanupErr.message : 'Unknown error',
          });
          process.exit(1);
        }
      })();
    });
  };

  process.on('SIGTERM', () => shutdown('SIGTERM'));
  process.on('SIGINT', () => shutdown('SIGINT'));
}
