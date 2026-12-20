import { z } from 'zod';

/**
 * Fail-fast environment validation schema.
 * SECURITY:
 * - Zero hardcoded defaults for secrets, tokens, keys, or DB URLs.
 * - Validate once during process bootstrap before binding any port.
 * - Never log the parsed env object.
 */
const csvOriginsSchema = z
  .string()
  .min(1)
  .transform((raw) =>
    raw
      .split(',')
      .map((origin) => origin.trim())
      .filter((origin) => origin.length > 0),
  )
  .refine(
    (origins) =>
      origins.length > 0 &&
      origins.every((origin) => {
        try {
          const parsed = new URL(origin);
          return parsed.protocol === 'https:' || parsed.protocol === 'http:';
        } catch {
          return false;
        }
      }),
    { message: 'CORS_ALLOWED_ORIGINS must be a comma-separated list of valid http(s) origins.' },
  );

export const envSchema = z
  .object({
    NODE_ENV: z.enum(['development', 'test', 'staging', 'production']),
    PORT: z.coerce.number().int().min(1).max(65535).default(3000),
    SERVICE_NAME: z.string().trim().min(1).max(80),
    LOG_LEVEL: z.enum(['trace', 'debug', 'info', 'warn', 'error', 'fatal']).default('info'),

    // Database & cache (credentials always injected via environment/secret manager)
    DATABASE_URL: z.string().url().refine((u) => u.startsWith('postgres://') || u.startsWith('postgresql://'), {
      message: 'DATABASE_URL must use postgres:// or postgresql:// scheme.',
    }),
    DATABASE_POOL_MAX: z.coerce.number().int().min(1).max(100).default(20),
    REDIS_URL: z.string().url().optional(),

    // Security & auth (high-entropy secrets required; generate via CSPRNG >= 32 bytes)
    JWT_ISSUER: z.string().url(),
    JWT_AUDIENCE: z.string().trim().min(1).max(128),
    JWT_PUBLIC_KEY_PEM: z.string().min(64),
    SESSION_SECRET: z.string().min(32),
    CORS_ALLOWED_ORIGINS: csvOriginsSchema,
    TRUST_PROXY_HOPS: z.coerce.number().int().min(0).max(5).default(1),

    // Operational controls
    RATE_LIMIT_WINDOW_MS: z.coerce.number().int().min(1000).max(3_600_000).default(60_000),
    RATE_LIMIT_MAX_REQUESTS: z.coerce.number().int().min(10).max(10_000).default(120),
    BODY_SIZE_LIMIT: z.string().trim().min(2).max(16).default('256kb'),
    SHUTDOWN_TIMEOUT_MS: z.coerce.number().int().min(1000).max(60_000).default(10_000),
  })
  .superRefine((env, ctx) => {
    if (env.NODE_ENV === 'production') {
      const hasInsecureOrigin = env.CORS_ALLOWED_ORIGINS.some((origin) => origin.startsWith('http://'));
      if (hasInsecureOrigin) {
        ctx.addIssue({
          code: z.ZodIssueCode.custom,
          path: ['CORS_ALLOWED_ORIGINS'],
          message: 'All CORS_ALLOWED_ORIGINS must use https:// in production.',
        });
      }
    }
  });

export type AppEnv = z.infer<typeof envSchema>;

/**
 * Validates `source` (defaults to `process.env`) and throws a concise list of
 * invalid variable names WITHOUT printing secret values.
 */
export function loadEnv(source: Readonly<Record<string, string | undefined>> = process.env): AppEnv {
  const parsed = envSchema.safeParse(source);
  if (!parsed.success) {
    const summary = parsed.error.issues
      .map((issue) => `  - ${issue.path.join('.') || 'env'}: ${issue.message}`)
      .join('\n');
    throw new Error(`Invalid environment configuration:\n${summary}`);
  }
  return Object.freeze(parsed.data);
}
