# Secrets Management Specification

> **Standards:** OWASP ASVS v4.0.3 V2.10 & V6.4 (Level 2), `.gitleaks.toml`.  
> **Rule:** Zero secrets in git, source code, container images, CI logs, frontend bundles, documentation, or AI prompts.

---

## 1. Threat Vectors

- Committing `.env`, private keys, cloud credentials, DB passwords, or webhook signing secrets to git (even briefly — bots scrape public commits in seconds).
- Exposing server secrets via client bundle prefixes (`NEXT_PUBLIC_*`, `VITE_*`, `EXPO_PUBLIC_*`).
- Sharing one static master secret across dev, staging, and production.
- Long-lived static CI/CD cloud access keys instead of ephemeral OIDC federation.
- Leaking secrets in stack traces, error trackers (Sentry), or structured logs.
- Weak fallback defaults (`process.env.JWT_SECRET ?? 'dev-secret'`).

---

## 2. Secret Classification & Storage Rules

| Environment | Approved Secret Store | Injection Method |
|---|---|---|
| Local development | `.env.local` (gitignored) with non-prod sandbox keys | Local runtime loader; commit `.env.example` with `<PLACEHOLDER>` only |
| CI/CD pipelines | GitHub Actions OIDC → AWS STS / GCP WIF / Vault | Ephemeral short-lived tokens; masked secrets |
| Staging / Production | AWS Secrets Manager, GCP Secret Manager, HashiCorp Vault, Azure Key Vault, Doppler | Runtime env/volume mount with IAM least privilege — never baked into Docker layers |
| Frontend / Mobile | **NO secrets permitted** | Only public identifiers (`NEXT_PUBLIC_STRIPE_PUBLISHABLE_KEY`, public API URL) |

---

## 3. Fail-Fast Runtime Environment Validation (TypeScript / Zod)

Never use fallback secrets like `|| 'secret'`. Validate **every** required env var at process boot and crash immediately if missing or malformed:

```ts
import { z } from 'zod';

const envSchema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'production']),
  PORT: z.coerce.number().int().min(1).max(65535).default(3000),
  DATABASE_URL: z.string().url().refine(
    (u) => u.startsWith('postgres://') || u.startsWith('postgresql://'),
    'DATABASE_URL must be a PostgreSQL connection string',
  ),
  SESSION_HMAC_SECRET: z.string().min(32, 'Must be at least 256 bits of entropy'),
  ENCRYPTION_KEY_B64: z.string().refine(
    (b64) => Buffer.from(b64, 'base64').length === 32,
    'ENCRYPTION_KEY_B64 must decode to exactly 32 bytes (AES-256)',
  ),
  STRIPE_WEBHOOK_SECRET: z.string().min(20),
  ALLOWED_ORIGINS: z.string().min(1),
});

export type Env = z.infer<typeof envSchema>;

export function loadEnv(): Env {
  const parsed = envSchema.safeParse(process.env);
  if (!parsed.success) {
    // Print ONLY variable names and constraint failures — NEVER values!
    const issues = parsed.error.issues.map((i) => `${i.path.join('.')}: ${i.message}`).join('\n');
    throw new Error(`Invalid environment configuration:\n${issues}`);
  }
  return parsed.data;
}
```

### Example `.env.example` (Safe to Commit)
```env
NODE_ENV=development
PORT=3000
DATABASE_URL=postgres://<DB_USER>:<DB_PASSWORD>@localhost:5432/<DB_NAME>
SESSION_HMAC_SECRET=<REPLACE_WITH_32_BYTE_BASE64URL_RANDOM_SECRET>
ENCRYPTION_KEY_B64=<REPLACE_WITH_32_BYTE_BASE64_KEY>
STRIPE_WEBHOOK_SECRET=<REPLACE_WITH_STRIPE_WEBHOOK_SIGNING_SECRET>
ALLOWED_ORIGINS=http://localhost:3000
```

---

## 4. Rotation Schedule & Zero-Downtime Pattern

| Secret Type | Rotation Interval | Strategy |
|---|---|---|
| Cloud IAM / CI credentials | Ephemeral (≤ 1h via OIDC) | Never static |
| JWT signing keypair (Ed25519/RS256) | Every 90 days | Dual-key JWKS (`kid` rollover) |
| Data Encryption Key (DEK) / KEK | KEK annually / DEK on re-encrypt | Envelope encryption with `key_version` column |
| Webhook signing secrets | Every 90–180 days | Dual-secret window (verify current + previous) |
| DB passwords | Every 90 days (or IAM DB auth) | Dual-user / Secrets Manager auto-rotation |
| Third-party API keys | Every 90–180 days | Create new → deploy → revoke old |

---

## 5. Incident Response: Leaked Secret Playbook

If a real secret is ever committed, logged, pasted into chat, or exposed in a bundle:

1. **Assume immediately compromised** — git force-push/rewrite does **NOT** revoke a leaked secret.
2. **Rotate & revoke** the secret at the provider immediately (within minutes).
3. Audit provider access logs for unauthorized usage during the exposure window.
4. Remove the secret from current branch **and** purge from git history (`git filter-repo`) only *after* rotation.
5. Add a targeted `.gitleaks.toml` rule or pre-commit hook to prevent recurrence, and write a brief post-incident note.

---

## 6. Secret Scanning (`.gitleaks.toml` & Pre-Commit)

Developer OS ships `.gitleaks.toml` blocking:
- High-entropy `api_key`, `secret_key`, `private_key`, `access_token`, `auth_token`, `db_password`, `jwt_secret` assignments.
- Embedded passwords inside `postgres://`, `mysql://`, and `mongodb://` URIs.
- All default Gitleaks provider patterns (AWS, GCP, Stripe, GitHub, Slack, OpenAI, private keys).

Run locally and in CI:
```powershell
gitleaks detect --config .gitleaks.toml --source . --redact
```

---

## 7. Negative Test Cases

- [ ] Booting production app with missing `SESSION_HMAC_SECRET` or short (`"abc"`) key crashes cleanly at startup without printing env values.
- [ ] Running `pnpm build` and inspecting `.next/static` / `dist/` confirms zero server secret names or values exist in client bundles.
- [ ] Running `gitleaks detect --config .gitleaks.toml --redact` exits `0`.

---

## 8. Audit Verification Items

- [ ] Zero `.env` files (other than `.env*.example`) tracked in git.
- [ ] Pre-commit secret hook and CI Gitleaks workflow both active and blocking.
- [ ] Secret rotation runbook tested within last 6 months.
- [ ] Zero `Dockerfile` `ENV` or `ARG` statements carry real secrets.
