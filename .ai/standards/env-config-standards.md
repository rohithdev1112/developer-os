# Environment & Configuration Standards

> **Scope:** Schema-validated environment variables, secret management, environment separation, fail-fast boot validation, and runtime safety across Node.js, Next.js, React Native, and PHP 8.3+.

---

## 1. Non-Negotiable Principles

1. **Single Validated Config Module:** Parse and validate ALL environment variables **once at process boot** inside `src/config/env.ts` (or PHP `config/*.php` DTOs). **Never scatter `process.env.FOO` or `env('FOO')` across domain/application code.**
2. **Fail Fast at Startup:** If any required variable is missing, malformed, or insecure (e.g., weak `JWT_SECRET` < 32 bytes, `http://` in prod where `https://` is required), crash immediately with a descriptive error listing **variable names only** (never print secret values!).
3. **Zero Secrets in Source Control:** Only commit `.env.example` containing placeholder descriptions and non-secret defaults. Never commit `.env`, `.env.local`, `.env.production`, or credentials JSON.
4. **Client vs. Server Separation (CRITICAL):**
   - `NEXT_PUBLIC_*` / `EXPO_PUBLIC_*` / `VITE_*` variables are **publicly bundled into client JavaScript** — anyone can inspect them.
   - **Never** prefix secrets, API private keys, DB URLs, webhook signing secrets, or service-role tokens with public prefixes.
5. **Immutable Config Object:** Export a `Object.freeze()` / `readonly` typed config object (or PHP `readonly class`). Domain layers receive scalar config values via constructor injection — never the raw global config object.

---

## 2. Canonical Fail-Fast Validation Pattern (TypeScript + Zod)

```ts
import { z } from 'zod';

const envSchema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'staging', 'production']).default('development'),
  PORT: z.coerce.number().int().min(1).max(65535).default(3000),
  LOG_LEVEL: z.enum(['debug', 'info', 'warn', 'error']).default('info'),
  DATABASE_URL: z.string().url().startsWith('postgres'),
  REDIS_URL: z.string().url().startsWith('redis'),
  JWT_SECRET: z.string().min(32, 'JWT_SECRET must be at least 32 characters'),
  CORS_ALLOWED_ORIGINS: z.string().min(1),
  STRIPE_SECRET_KEY: z.string().startsWith('sk_'),
  STRIPE_WEBHOOK_SECRET: z.string().startsWith('whsec_'),
}).superRefine((env, ctx) => {
  if (env.NODE_ENV === 'production' && env.STRIPE_SECRET_KEY.startsWith('sk_test_')) {
    ctx.addIssue({
      code: z.ZodIssueCode.custom,
      path: ['STRIPE_SECRET_KEY'],
      message: 'Live Stripe key required in production.',
    });
  }
});

export type AppEnv = Readonly<z.infer<typeof envSchema>>;

export function loadEnv(source: NodeJS.ProcessEnv = process.env): AppEnv {
  const parsed = envSchema.safeParse(source);
  if (!parsed.success) {
    const keys = parsed.error.issues.map((i) => `${i.path.join('.')}: ${i.message}`).join('; ');
    throw new Error(`Invalid environment configuration: ${keys}`);
  }
  return Object.freeze(parsed.data);
}
```

---

## 3. Secret Storage & Rotation Matrix

| Environment | Approved Secret Store | Forbidden |
|---|---|---|
| Local dev | Gitignored `.env.local` (sandbox/test credentials only!) | Copying production keys to laptops |
| CI/CD | GitHub Actions / GitLab encrypted OIDC + Vault/Secrets Manager | Hardcoded YAML strings or long-lived static deploy keys |
| Staging / Production | AWS Secrets Manager / GCP Secret Manager / Azure Key Vault / Doppler / Infisical | Plaintext files on VM, Docker `ENV` baked into image layers, `Dockerfile ARG` |

**Rotation policy:** Support **dual-key / grace-window rotation** for JWT signing keys (`jwks` / `kid`), webhook secrets (verify against current + previous during window), and API keys so rotation causes zero downtime.

---

## 4. Environment Separation Rules

- **Strict isolation:** `dev`, `test`, `staging`, and `production` must use completely separate databases, Redis instances, S3 buckets, Stripe/payment accounts, encryption keys, and OAuth apps.
- **No prod data in dev/staging:** Never restore unmasked production DB dumps into developer machines or staging; use synthetic seeders or deterministically anonymized snapshots.
- **Config parity:** Every new env var must be added simultaneously to `env.ts` schema, `.env.example`, deployment IaC/manifests, and CI test config.

---

## 5. Verification Checklist

- [ ] App fails fast on boot when a required env var is missing or violates format/security constraints.
- [ ] Zero direct `process.env.*` / `getenv()` calls exist outside `config/`.
- [ ] `.env.example` is up-to-date and contains zero real credentials.
- [ ] Zero secrets exposed via `NEXT_PUBLIC_*`, `EXPO_PUBLIC_*`, or `VITE_*` prefixes.
- [ ] Boot error messages list variable names/rules only — never print actual secret values.
- [ ] Secret rotation supported without downtime for signing/webhook keys.
