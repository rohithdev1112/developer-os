# Environments, Configuration & Secrets Management

> **Scope:** Environment isolation, 12-Factor config validation, secrets lifecycle/rotation, feature flags, and secret-leak response.

---

## 1. Environment Taxonomy & Isolation

| Environment | Purpose | Data Policy | Access & Credentials |
|---|---|---|---|
| `local` | Developer workstation (Docker Compose / native) | Synthetic fixtures only—**never** prod dumps | Dev-only disposable creds |
| `ci` | Ephemeral automated test runners | Synthetic / seeded per run | No prod network or secrets |
| `ephemeral` (PR preview) | Short-lived per-PR verification, auto-TTL destroyed | Synthetic or masked subset | Isolated namespace/DB schema |
| `staging` | Pre-prod release mirror (same topology/IaC/engine versions) | Anonymized/synthetic (zero raw PII/PAN) | Separate cloud account/VPC/KMS key |
| `production` | Live customer traffic | Real regulated data, encrypted at rest + in transit | Least-privilege, MFA/JIT, audited |

Strict isolation rule: **separate cloud accounts/projects, VPCs, KMS keys, databases, object buckets, and OAuth/webhook apps per environment.** Staging must never hold credentials capable of reading or writing production.

---

## 2. Configuration Schema Validation (Fail Fast)

- Separate **non-secret configuration** (hostnames, timeouts, feature flags, log levels — managed via IaC/ConfigMaps) from **secrets** (DB passwords, API keys, signing keys, TLS private keys — managed via Secrets Manager/Vault).
- Validate **all** required environment variables at process boot with a strict schema (Zod, Pydantic, Symfony OptionsResolver, typed PHP config bootstrap):
  - Reject missing keys, wrong types, insecure defaults (`APP_DEBUG=true` in `prod`, `http://` callback URLs in `prod`, weak `APP_KEY` length).
  - Never silently fall back to empty strings or dev defaults for security-critical settings (`JWT_SECRET`, `WEBHOOK_SECRET`, `DB_PASSWORD`).
- Store `.env.example` documenting every variable name, format, and safe placeholder—never real secrets.

---

## 3. Secrets Lifecycle & Storage Architecture

### 3.1 Approved Stores
- **Cloud-native:** AWS Secrets Manager / SSM Parameter Store (`SecureString`), GCP Secret Manager, Azure Key Vault.
- **Dedicated Vault:** HashiCorp Vault (dynamic short-lived DB/cloud leases, transit encryption, audit logs).
- **GitOps-encrypted:** SOPS + Age / KMS (never plaintext YAML/Terraform state). Encrypt remote Terraform state backends (S3 + KMS + locking) and restrict IAM access tightly.

### 3.2 Injection & Hygiene
- Deliver secrets at runtime via IAM/Workload Identity → memory/env/tmpfs (`/run/secrets/` mode `0400`/`0640`), never baked into container images, JS bundles, source code, or CI artifact archives.
- **Never** expose secrets in `NEXT_PUBLIC_*`, `VITE_*`, or client-side configs.
- Enable automatic structured-log redaction for known sensitive keys (`authorization`, `cookie`, `password`, `token`, `secret`, `api_key`, `signature`, `ssn`, `card_number`).
- Scope every API token/DB credential to the single service, minimum permissions, and explicit environment.

### 3.3 Rotation Protocol (Zero-Downtime Dual-Key)
Rotate credentials on schedule (e.g., DB creds every 30–90 days or dynamic Vault leases < 24h; signing keys every 90–180 days; TLS automated via ACME/cert-manager) and immediately on employee offboarding or suspected leak:
1. Provision new key (`v2`) alongside active key (`v1`).
2. Services accept **both** `v1` and `v2` for verification (webhook HMAC, JWT via `kid` header/JWKS) while signing/connecting with `v2`.
3. Roll out runtime consumers to pick up `v2` and verify zero `v1` usage via telemetry/audit logs.
4. Revoke and destroy `v1`.

---

## 4. Feature Flags & Kill Switches

Decouple **deployment** (shipping code to servers) from **release** (exposing behavior to users):
- Wrap risky or incremental features behind server-evaluated flags (LaunchDarkly, Unleash, Flagsmith, OpenFeature).
- Define a **safe default fallback** (usually `false` / old path) if the flag evaluation service is unreachable.
- Maintain **operational kill switches** (e.g., disable non-essential exports, pause external webhook retries, shed heavy analytics) for rapid incident mitigation.
- Enforce flag lifecycle hygiene: assign owner + expiry date on creation; remove stale permanent flags within 30 days after 100% rollout to prevent combinatorial dead code.
- Never use feature flags as a substitute for server-side authorization or tenant isolation.

---

## 5. Secret Scanning & Leak Response Runbook

- Enforce **Gitleaks** or **TruffleHog** both as a local pre-commit hook and a blocking CI gate (with GitHub Push Protection / Secret Scanning enabled where available).
- **If a secret is ever committed or exposed:**
  1. **Assume compromised immediately**—deleting the file in a follow-up commit does **not** remove it from Git history, forks, or caches.
  2. **Rotate/revoke the credential first** (highest priority; audit provider logs for unauthorized usage during exposure window).
  3. Update the secret store and verify all consumers run cleanly with the new credential.
  4. Scrub Git history (`git filter-repo`) and force-push only with coordinated team approval, then invalidate CI/build caches holding the old secret.
  5. Document timeline, blast radius, and preventive control in a blameless postmortem.
