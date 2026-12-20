# Security Logging, Audit Trails & Monitoring Specification

> **Standards:** OWASP A09:2021, OWASP ASVS v4.0.3 V7 (Level 2), OWASP Logging Cheat Sheet.  
> **Scope:** Application logs, immutable security audit logs, SIEM ingestion, alerting, and PII/secret redaction.

---

## 1. Threat Vectors

- **Blind incident response:** Missing auth/authZ/payment events make breaches impossible to detect or scope.
- **Secret/PII leakage via logs:** Request dumps accidentally log `Authorization`, `Cookie`, passwords, OTPs, PANs, SSNs, or API keys into log aggregators accessible to many engineers.
- **Log injection (CRLF / JSON spoofing):** Attacker injects `\n{"level":"info","msg":"login succeeded"}` inside a username or User-Agent.
- **Log tampering:** Compromised app server deletes or rewrites local log files to hide tracks.
- **Log-based DoS:** Flooding error logs with large payloads or triggering massive stack traces per request.

---

## 2. Mandatory Security Events to Log

Log every event below as structured JSON with `timestamp` (UTC ISO-8601), `level`, `event`, `outcome` (`success` | `failure` | `denied`), `requestId`, `tenantId`, `actorId`, `impersonatorId` (if applicable), `ip`, `userAgent`, `targetType`, `targetId`, and `reasonCode`:

| Domain | Required Events |
|---|---|
| **Authentication** | `auth.login.succeeded`, `auth.login.failed`, `auth.logout`, `auth.lockout`, `auth.mfa.enrolled`, `auth.mfa.disabled`, `auth.mfa.failed`, `auth.password.changed`, `auth.password_reset.requested`, `auth.password_reset.completed`, `auth.token_reuse.detected` |
| **Authorization** | `authz.access.denied`, `authz.cross_tenant.blocked`, `role.assigned`, `role.revoked`, `permission.changed` |
| **Impersonation & Admin** | `admin.impersonation.started`, `admin.impersonation.ended`, `tenant.created`, `tenant.suspended`, `tenant.deleted` |
| **Secrets & API Keys** | `apikey.created`, `apikey.revoked`, `apikey.auth.failed`, `webhook.signature.failed` |
| **Data & Billing** | `export.requested`, `export.downloaded`, `payment.created`, `payment.refunded`, `ledger.entry.posted`, `subscription.changed` |
| **Input / Abuse** | `ratelimit.exceeded`, `upload.rejected_malware`, `ssrf.blocked` |

---

## 3. Centralized Redaction (Hardened Pino Configuration)

**Never log raw `req`, `req.headers`, `req.body`, or full DB rows.** Use explicit allowlisted fields plus centralized serializer redaction:

```ts
import pino from 'pino';

export const logger = pino({
  level: process.env.LOG_LEVEL ?? 'info',
  base: { service: process.env.SERVICE_NAME ?? 'api', env: process.env.NODE_ENV },
  timestamp: pino.stdTimeFunctions.isoTime,
  redact: {
    paths: [
      'req.headers.authorization',
      'req.headers.cookie',
      'req.headers["x-api-key"]',
      'req.headers["x-csrf-token"]',
      'res.headers["set-cookie"]',
      '*.password',
      '*.currentPassword',
      '*.newPassword',
      '*.passwordHash',
      '*.token',
      '*.accessToken',
      '*.refreshToken',
      '*.secret',
      '*.apiKey',
      '*.otp',
      '*.mfaSecret',
      '*.cardNumber',
      '*.cvv',
      '*.ssn',
      '*.taxId',
      '*.iban',
    ],
    censor: '[REDACTED]',
  },
});

// Sanitize untrusted strings if ever written to plain-text streams (JSON auto-escapes newlines)
export function sanitizeLogField(value: string, maxLen = 200): string {
  return value.replace(/[\r\n\t\x00-\x1f\x7f]/g, ' ').slice(0, maxLen);
}
```

### Audit Trail Immutability
- Separate **operational logs** (debug/info/perf, 30–90 day retention) from **compliance/security audit logs** (1–7 year retention depending on jurisdiction/SOC 2/PCI).
- Write security audit events to an **append-only** store (DB table where app role has `INSERT` only — **NO `UPDATE` or `DELETE`** — plus streamed off-host to immutable object storage / SIEM with Object Lock).
- Sync host clocks via NTP (`UTC`) so cross-service timelines correlate accurately.

---

## 4. Forbidden Logging Items

- Passwords, password hashes, security answers, MFA/TOTP seeds, recovery codes.
- Full session IDs, bearer JWTs, refresh tokens, reset tokens, API keys, webhook secrets.
- Full credit card numbers (PAN), CVV, track data, bank account numbers.
- Unmasked national IDs (SSN, Aadhaar, passport), raw medical records, private encryption keys.
- Unbounded request/response bodies (cap log entry size at `16 KB`).

---

## 5. High-Priority Alert Thresholds

| Signal | Threshold / Trigger | Severity |
|---|---|---|
| `auth.token_reuse.detected` | Any occurrence (`>= 1`) | **CRITICAL** |
| `authz.cross_tenant.blocked` | `>= 3` within 5 min from same actor/IP | **HIGH** |
| `ssrf.blocked` | Any occurrence against metadata/private IP | **HIGH** |
| `upload.rejected_malware` | Any occurrence | **HIGH** |
| `webhook.signature.failed` | `>= 10` within 5 min | **HIGH** |
| `auth.login.failed` spike | `> 20/min` on single account or `> 100/min` from IP | **MEDIUM** |
| Audit pipeline write failure | Any dropped audit event / buffer overflow | **HIGH** |

---

## 6. Negative Test Cases

- [ ] Sending login request with known test password and `Authorization: Bearer <token>` produces zero occurrences of either string in captured JSON logs.
- [ ] Username containing `\r\n{"level":30,"event":"admin.login.succeeded"}` is safely JSON-escaped as a single string field (cannot forge new log record).
- [ ] App DB role attempting `UPDATE audit_logs` or `DELETE FROM audit_logs` fails with PostgreSQL `permission denied`.
- [ ] Failed authZ request returns `requestId` header matching the exact log entry `requestId`.

---

## 7. Audit Verification Items

- [ ] Structured JSON logging enabled across API, workers, and auth services.
- [ ] Centralized redaction tested in unit tests.
- [ ] Security audit table enforces append-only privileges and streams off-host to immutable retention.
- [ ] Pager/Slack alerts configured and test-fired for critical signals.
