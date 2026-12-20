# Security & Negative Authorization Testing

> **Purpose:** Prove security controls fail closed across authentication, RBAC/ABAC, multi-tenant isolation, input validation, injection, webhooks, uploads, SSRF, and DAST scanning.  
> **Companion:** [../security/owasp-checklist.md](../security/owasp-checklist.md) | [../reviews/security-review.md](../reviews/security-review.md).

---

## 1. Mandatory Automated Negative Auth Matrix (PR Blocker)

Every private endpoint, GraphQL resolver, Server Action, and queued export job must have executable tests verifying all cases:

| Case | Test Input | Expected Result |
|---|---|---|
| **Unauthenticated** | Missing, malformed, expired, or wrong-`alg` token/cookie | `401 Unauthorized` (RFC 9457, zero data leak) |
| **Wrong Role (BFLA)** | Viewer calls Admin delete/invite/refund/export endpoint | `403 Forbidden`, zero side effects / DB mutation |
| **Cross-Tenant Read (BOLA)** | Tenant A valid token requests `GET /resources/{tenantB_id}` | `404 Not Found` (preferred) or `403`, zero existence leak |
| **Cross-Tenant Write/Link** | Tenant A updates/deletes Tenant B ID or passes `customerId: tenantB_customerId` | Rejected (`404`/`422`), DB untouched |
| **Mass Assignment** | Send `role: "admin"`, `tenantId: tenantB`, `isPaid: true`, `priceMinor: 1` | Ignored or `422`/`400`; authoritative server values retained |
| **Session Lifecycle** | Reuse revoked refresh token / logged-out session cookie | `401 Unauthorized` + security event logged |
| **CSRF (Cookie Auth)** | Cross-origin unsafe POST missing token / mismatched `Origin` | `403 Forbidden` |

---

## 2. Injection, Parser & Boundary Tests

- **SQLi probes:** `' OR 1=1 --`, `1; DROP TABLE users;--`, invalid `sort=name;SELECT pg_sleep(5)`. Assert parameterized binding / strict allowlist rejection (`400`/`422`) and zero `500` SQL errors.
- **NoSQLi probes (MongoDB):** Query/body containing `{"email": {"$ne": null}}`, `{"$where": "1==1"}`, dotted prototype keys (`__proto__`, `constructor.prototype`). Assert Zod rejects non-scalar inputs.
- **XSS probes:** Stored fields containing `<img src=x onerror=alert(1)>`, `javascript:alert(1)` in URL inputs. Assert JSX escapes literally or protocol allowlist rejects URL.
- **Path Traversal & Uploads:** Filename `../../etc/passwd`, disguised executable renamed to `.png` (wrong magic bytes), oversized file > cap, SVG containing `<script>`. Assert rejection before storage write.
- **SSRF probes:** Webhook/import URL set to `http://127.0.0.1:8080`, `http://169.254.169.254/latest/meta-data/`, `http://[::1]`, `file:///etc/passwd`, or redirect hopping to private IP. Assert block before connection.
- **Webhook Security:** Valid HMAC passes; tampered byte fails (`401`); stale timestamp (>5 min) fails (`401`); replayed `eventId` is idempotent no-op (`200`).
- **Rate Limit & Brute Force:** Exceed auth/OTP/reset threshold → `429 Too Many Requests` with `Retry-After`.

---

## 3. Automated Security CI Pipeline Tools

| Category | Recommended Tool | Mode | Gate |
|---|---|---|---|
| **Secret Scanning** | `gitleaks detect --config .gitleaks.toml` | Every PR + pre-commit | **BLOCK** on any finding |
| **Dependency SCA** | `pnpm audit --audit-level=high` / `composer audit` | Every PR + daily | **BLOCK** on reachable HIGH/CRITICAL |
| **SAST** | Semgrep (`p/owasp-top-ten`, `p/typescript`, `p/php`) / CodeQL | Every PR | **BLOCK** on ERROR severity |
| **Container / IaC** | Trivy (`image` + `config`) / `hadolint` | Build / PR | **BLOCK** on fixable CRITICAL |
| **DAST (Dynamic)** | OWASP ZAP Baseline / API scan (OpenAPI-driven) | Nightly / pre-release (staging ONLY) | Triage all Medium+; block High |

---

## 4. Safety & Ethics Rules

- Never run fuzzers, DAST scanners, or exploit probes against production or third-party systems without written authorization.
- Never commit live exploit payloads targeting real infrastructure or real stolen credentials as test fixtures.
- Track accepted false positives with explicit inline rationale, owner, and expiry date — never disable an entire ruleset.
