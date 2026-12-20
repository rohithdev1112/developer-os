# OWASP Top 10:2021 — Engineering Specification

> **Standard:** OWASP Top 10:2021 mapped to OWASP ASVS v4.0.3 Level 2 controls.  
> **Scope:** All web applications, APIs, background workers, and admin portals.

---

## Quick Threat Matrix

| ID | Category | Primary Mitigation | Deep-Dive Spec |
|---|---|---|---|
| A01:2021 | Broken Access Control | Deny-by-default RBAC/ABAC, ownership & tenant checks on every query | [authorization-rbac-abac.md](./authorization-rbac-abac.md) |
| A02:2021 | Cryptographic Failures | TLS 1.3, Argon2id, AES-256-GCM, vault-managed keys | [cryptography.md](./cryptography.md) |
| A03:2021 | Injection | Parameterized queries, strict allowlists, no `eval`/shell concat | [sql-injection.md](./sql-injection.md), [nosql-injection.md](./nosql-injection.md), [xss.md](./xss.md) |
| A04:2021 | Insecure Design | Threat modeling, invariant enforcement, idempotency, rate limits | [api-security.md](./api-security.md) |
| A05:2021 | Security Misconfiguration | Hardened headers, fail-closed CORS, minimal container images | [headers.md](./headers.md) |
| A06:2021 | Vulnerable & Outdated Components | Lockfile pinning, SCA, SBOM, automated patch PRs | [supply-chain.md](./supply-chain.md) |
| A07:2021 | Identification & Authentication Failures | MFA, strong password hashing, session rotation, enumeration defense | [authentication.md](./authentication.md) |
| A08:2021 | Software & Data Integrity Failures | Signed artifacts, webhook HMAC verification, safe deserialization | [webhook-security.md](./webhook-security.md), [supply-chain.md](./supply-chain.md) |
| A09:2021 | Security Logging & Monitoring Failures | Structured JSON audit logs, PII redaction, alerting on anomalies | [logging.md](./logging.md) |
| A10:2021 | Server-Side Request Forgery (SSRF) | Egress allowlists, DNS resolution + private IP blocking, IMDSv2 | [ssrf.md](./ssrf.md) |

---

## A01:2021 — Broken Access Control

### Threat Vectors
- Modifying URL/body IDs (`GET /api/v1/invoices/1024`) to access another user's or tenant's resource (IDOR/BOLA).
- Calling admin endpoints without role verification (function-level auth bypass / BFLA).
- Relying on hidden UI buttons, Next.js middleware alone, or client-supplied `role`/`tenantId`.
- Forced browsing or path traversal (`../../etc/passwd`) on file downloads.

### Vulnerable vs Hardened Pattern (TypeScript / Express)
```ts
// VULNERABLE: Trusts route param ID without tenant or owner scope
app.get('/api/v1/invoices/:id', requireAuth, async (req, res) => {
  const invoice = await db.invoice.findUnique({ where: { id: req.params.id } });
  return res.json(invoice);
});

// HARDENED: Enforces tenant scope + ownership/permission predicate in the DB query
app.get('/api/v1/invoices/:id', requireAuth, requirePermission('invoices:read'), async (req, res) => {
  const { id } = invoiceIdSchema.parse(req.params);
  const principal = req.auth; // Derived strictly from verified server session/JWT

  const invoice = await db.invoice.findFirst({
    where: {
      id,
      tenantId: principal.tenantId,
      ...(principal.hasScope('invoices:read:any') ? {} : { ownerId: principal.userId }),
    },
    select: { id: true, number: true, totalMinor: true, currency: true, status: true },
  });

  if (!invoice) {
    // Return 404 (not 403) to avoid leaking resource existence across tenants
    return res.status(404).json({
      type: 'https://errors.example.com/not-found',
      title: 'Resource not found',
      status: 404,
    });
  }
  return res.json(invoice);
});
```

---

## A02:2021 — Cryptographic Failures

### Requirements
- TLS 1.2+ mandatory (TLS 1.3 preferred); HSTS `max-age=63072000; includeSubDomains; preload`.
- Passwords hashed with Argon2id (`memoryCost: 65536`, `timeCost: 3`, `parallelism: 1`). Never MD5, SHA-1, SHA-256, or unsalted hashes.
- Symmetric encryption at field level: AES-256-GCM with fresh 96-bit CSPRNG nonce per encryption and AAD binding `(tenantId, tableName, recordId, fieldName)`.
- Zero hardcoded keys; rotate keys via KMS/Vault key versions (`keyId` stored alongside ciphertext).

---

## A03:2021 — Injection

### Threat Vectors
SQLi, NoSQL operator injection, OS command injection (`exec`/`child_process`), template injection (SSTI), LDAP/XPath injection, DOM/stored/reflected XSS.

### Vulnerable vs Hardened Pattern (Node.js OS Command Execution)
```ts
// VULNERABLE: Shell interpolation enables command injection via filename
import { exec } from 'node:child_process';
exec(`convert ${userFilename} -resize 800x800 out.webp`);

// HARDENED: execFile without shell + strict allowlisted path inside sandbox dir
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import path from 'node:path';

const execFileAsync = promisify(execFile);
const SAFE_ID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

async function resizeImage(assetId: string, baseDir: string): Promise<string> {
  if (!SAFE_ID_RE.test(assetId)) throw new Error('Invalid asset ID');
  const resolvedBase = path.resolve(baseDir);
  const inputPath = path.resolve(resolvedBase, `${assetId}.png`);
  const outputPath = path.resolve(resolvedBase, `${assetId}.webp`);
  if (!inputPath.startsWith(resolvedBase + path.sep)) throw new Error('Path traversal rejected');

  await execFileAsync('/usr/bin/convert', [inputPath, '-resize', '800x800', outputPath], {
    shell: false,
    timeout: 10_000,
  });
  return outputPath;
}
```

---

## A04:2021 — Insecure Design

### Mandatory Controls
- Threat model every new feature handling auth, multi-tenancy, money, PII, uploads, or outbound requests.
- Enforce business invariants atomically in the database (e.g., `CHECK (balance_minor >= 0)`, transactional conditional updates `UPDATE ... WHERE stock >= $qty`).
- Compute prices, taxes, discounts, and entitlements exclusively on the server using integer minor units or fixed-precision `DECIMAL`.
- Protect expensive workflows (signup, OTP, password reset, checkout, export) with per-principal and per-IP rate limits and idempotency keys.

---

## A05:2021 — Security Misconfiguration

### Mandatory Controls
- Production builds disable debug mode, stack traces, directory listings, Swagger/GraphQL Playground (unless authenticated internal), and sample accounts.
- Apply strict security headers from [headers.md](./headers.md).
- Configure CORS with an explicit origin allowlist; never combine `Access-Control-Allow-Credentials: true` with wildcard or blindly reflected `Origin`.
- Run containers as non-root (`USER 10001`), read-only root filesystem, minimal base image (distroless/alpine), dropped Linux capabilities (`cap_drop: [ALL]`).

---

## A06:2021 — Vulnerable and Outdated Components

### Mandatory Controls
- Commit lockfiles (`pnpm-lock.yaml`, `composer.lock`, `package-lock.json`). Use frozen installs in CI (`pnpm install --frozen-lockfile`, `composer install --no-dev --prefer-dist`).
- Fail CI on critical/high CVEs with reachable paths (`pnpm audit`, `composer audit`, Trivy, Dependabot/Renovate).
- Generate and archive SBOM (CycloneDX) for every production release.

---

## A07:2021 — Identification and Authentication Failures

### Mandatory Controls
- Enforce phishing-resistant MFA (WebAuthn/Passkeys) or TOTP for admins, billing users, and sensitive tenant roles.
- Uniform login/reset error messages and constant-time comparisons to eliminate user enumeration.
- Rotate session IDs on login, MFA elevation, and privilege change; revoke all sessions on password change or compromise.
- Enforce lockout/backoff + rate limiting on credential and OTP endpoints.

---

## A08:2021 — Software and Data Integrity Failures

### Vulnerable vs Hardened Pattern (Deserialization — PHP)
```php
// VULNERABLE: PHP unserialize() on untrusted input enables POP-chain RCE
$payload = unserialize($_COOKIE['prefs']);

// HARDENED: Signed/verified JSON with strict schema validation
$raw = $_COOKIE['prefs'] ?? '';
$decoded = json_decode($raw, true, 16, JSON_THROW_ON_ERROR);
$prefs = PreferencesDto::fromValidatedArray($decoded);
```

### Additional Controls
- Never use `eval`, `new Function`, `yaml.load` (unsafe), `pickle.loads`, or `unserialize` on untrusted payloads.
- Use Subresource Integrity (SRI) for any third-party CDN script (or self-host).
- Verify webhook HMAC signatures over raw request bytes before parsing JSON.

---

## A09:2021 — Security Logging and Monitoring Failures

- Log authentication events (success/failure/lockout), authorization denials (`403`), role changes, secret rotations, payment state transitions, and admin impersonation with `requestId`, `tenantId`, `actorId`, `ip`, `userAgent`, and `outcome`.
- Redact `Authorization`, `Cookie`, `password`, `token`, `secret`, PAN, SSN, and API keys centrally before serialization.
- Alert on spikes in `401`/`403`/`429`, impossible travel, repeated webhook signature failures, and cross-tenant query denials.

---

## A10:2021 — Server-Side Request Forgery (SSRF)

- Never fetch arbitrary user-supplied URLs directly.
- Enforce HTTPS-only, explicit domain allowlist, pre-flight DNS resolution rejecting private/loopback/link-local/multicast/metadata IPs (`169.254.169.254`, `10.0.0.0/8`, `127.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`, `::1`, `fc00::/7`, `fe80::/10`), and disable automatic redirects or re-validate every hop.
- Pin the resolved IP on the outbound socket to prevent DNS rebinding (TOCTOU). Full spec: [ssrf.md](./ssrf.md).

---

## Negative Test Cases

- [ ] A01: User A receives `404` when requesting User B's record ID and Tenant B's record ID.
- [ ] A01: Standard user receives `403` calling every `POST/PUT/PATCH/DELETE` admin endpoint.
- [ ] A02: Inspect DB user rows to verify Argon2id hash prefix `$argon2id$` and zero plaintext secrets/PII fields.
- [ ] A03: Fuzz endpoints with `' OR '1'='1`, `{"$ne": null}`, `../../etc/passwd`, `$(id)`, `<script>alert(1)</script>`.
- [ ] A05: Verify production HTTP responses omit `X-Powered-By`, stack traces, and wildcard credentialed CORS.
- [ ] A08: Tamper 1 byte of cookie/webhook payload and assert rejection (`401`/`400`).
- [ ] A10: Pass `http://169.254.169.254/latest/meta-data/`, `http://127.0.0.1:8080`, `http://[::ffff:169.254.169.254]` to URL-accepting features and assert rejection.

---

## Audit Verification Items

- [ ] Threat model reviewed for all A01–A10 categories relevant to the service.
- [ ] All automated SAST (Semgrep/CodeQL), SCA, and secret-scanning (Gitleaks) checks pass cleanly.
- [ ] Zero unresolved `BLOCKER`/`HIGH` findings against this baseline.
- [ ] Residual risks documented in an ADR with owner and expiry date.
