# Configuration, Environment Variables & Secrets Management Standard

> **Scope:** Type-safe fail-fast startup configuration, secret separation, rotation, feature flags, and environment parity.  
> **Companion Specs:** [nodejs.md](./nodejs.md) · [logging.md](./logging.md) · [payments.md](./payments.md)

---

## 1. Non-Negotiable Rules

1. **Validate once at boot, fail fast.** Parse `process.env` through a single strict Zod schema in `src/config/env.ts` before opening sockets or accepting traffic. Exit non-zero immediately with clear missing-key names (never print secret values!).
2. **Freeze config.** Export a deeply `Readonly` object. **Forbid** direct `process.env.*` reads anywhere outside `src/config/`.
3. **Zero secrets in source control.** Never commit `.env`, `.env.production`, private keys, PEM files, or API tokens. Commit only `.env.example` with sanitized placeholder values.
4. **Separate non-secret config from secrets.** Store runtime toggles/URLs in config maps / env vars; inject secrets at runtime from a secret manager (AWS Secrets Manager, GCP Secret Manager, Vault, Doppler, Infisical) via short-lived IAM roles.
5. **Production safety assertions.** Reject sandbox keys (`sk_test_`), `http://` external origins, wildcard CORS, `LOG_LEVEL=trace`, or insecure dev secrets whenever `NODE_ENV === 'production'`.

---

## 2. Typed Fail-Fast Schema (`src/config/env.ts`)

```ts
import { z } from 'zod';

const boolString = z.enum(['true', 'false']).transform((v) => v === 'true');

const envSchema = z
  .object({
    NODE_ENV: z.enum(['development', 'test', 'staging', 'production']),
    SERVICE_NAME: z.string().min(1).default('core-api'),
    PORT: z.coerce.number().int().min(1).max(65535).default(3000),
    LOG_LEVEL: z.enum(['fatal', 'error', 'warn', 'info', 'debug']).default('info'),
    TRUST_PROXY_HOPS: z.coerce.number().int().min(0).max(5).default(1),

    DATABASE_URL: z.string().url().refine((u) => u.startsWith('postgres://') || u.startsWith('postgresql://'), {
      message: 'DATABASE_URL must be a PostgreSQL connection URI',
    }),
    DATABASE_POOL_MAX: z.coerce.number().int().min(2).max(100).default(15),
    DATABASE_SSL: boolString.default('true'),

    REDIS_CACHE_URL: z.string().url(),
    REDIS_QUEUE_URL: z.string().url(),

    ALLOWED_ORIGINS: z
      .string()
      .min(1)
      .transform((raw) => raw.split(',').map((s) => s.trim()).filter(Boolean)),

    JWT_ISSUER: z.string().url(),
    JWT_AUDIENCE: z.string().min(1),
    JWT_JWKS_URL: z.string().url(),

    STRIPE_SECRET_KEY: z.string().min(16),
    STRIPE_WEBHOOK_SECRETS: z
      .string()
      .min(16)
      .transform((raw) => raw.split(',').map((s) => s.trim()).filter(Boolean)), // supports dual-secret rotation

    S3_BUCKET: z.string().min(3),
    S3_REGION: z.string().min(2),

    PROBLEM_BASE_URL: z.string().url(),
  })
  .superRefine((env, ctx) => {
    if (env.NODE_ENV === 'production') {
      if (!env.DATABASE_SSL) {
        ctx.addIssue({ code: 'custom', path: ['DATABASE_SSL'], message: 'DATABASE_SSL must be true in production' });
      }
      if (env.STRIPE_SECRET_KEY.startsWith('sk_test_')) {
        ctx.addIssue({ code: 'custom', path: ['STRIPE_SECRET_KEY'], message: 'Test Stripe key forbidden in production' });
      }
      if (env.ALLOWED_ORIGINS.some((o) => o === '*' || o.startsWith('http://'))) {
        ctx.addIssue({ code: 'custom', path: ['ALLOWED_ORIGINS'], message: 'Wildcard or HTTP origins forbidden in production' });
      }
      if (!env.JWT_ISSUER.startsWith('https://')) {
        ctx.addIssue({ code: 'custom', path: ['JWT_ISSUER'], message: 'JWT_ISSUER must use HTTPS in production' });
      }
    }
  });

export type AppEnv = Readonly<z.infer<typeof envSchema>>;

export function loadEnv(source: NodeJS.ProcessEnv = process.env): AppEnv {
  const parsed = envSchema.safeParse(source);
  if (!parsed.success) {
    // Log ONLY key names & error messages — NEVER print source env values!
    const issues = parsed.error.issues.map((i) => `${i.path.join('.')}: ${i.message}`).join('\n  ');
    throw new Error(`Invalid environment configuration:\n  ${issues}`);
  }
  return Object.freeze(parsed.data);
}
```

---

## 3. Secret Rotation & Multi-Key Patterns

Design every cryptographic secret as a **comma-separated list / keyed ring** from day one so rotation never requires downtime:
- **Webhook signing secrets:** Verify against all active secrets (`[current, previous]`); sign outbound with `current`.
- **JWT signing keys:** Publish JWKS with `kid` (key ID); rotate by adding new `kid`, signing with new key, retiring old `kid` after max access-token TTL (`+15m`).
- **Encryption keys (envelope encryption):** Store `key_version` alongside ciphertext so background re-encryption migrates seamlessly.
- **Database credentials:** Support short-lived IAM tokens or blue/green password rotation.

---

## 4. Feature Flags vs Config

- **Static config (`env.ts`):** Infrastructure topology, URLs, ports, pool sizes, crypto keys (deploy-time changes).
- **Dynamic feature flags (DB / Unleash / LaunchDarkly / OpenFeature):** Gradual tenant rollouts, kill switches, plan gating, beta experiments (zero-redeploy changes, always safe default `false`, log flag evaluation changes in audit trail).

---

## 5. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Missing env var discovered 3 hours after deploy on first email send | Strict Zod boot validation fails container readiness immediately. |
| Sandbox payment key deployed to production | `superRefine` rejects `sk_test_` when `NODE_ENV === 'production'`. |
| Secret dumped in crash log | Print only Zod field paths/messages; never serialize `process.env`. |
| `process.env.FEATURE_X` typo silently false | Forbid raw `process.env` access via ESLint `no-process-env` rule outside `src/config/`. |
| Secret leaked in Git history | Enable GitHub Push Protection + Gitleaks pre-commit/CI; rotate immediately if committed. |
