# PR Risk Review Matrix

> **Authority:** Inherits [../../../AGENTS.md](../../../AGENTS.md), [../../../.ai/standards/pull-request-standards.md](../../../.ai/standards/pull-request-standards.md), [../../../.ai/reviews/pr-review.md](../../../.ai/reviews/pr-review.md), and [../../../automation/github/CODEOWNERS.enterprise.template](../../../automation/github/CODEOWNERS.enterprise.template).  
> **Classification Rule:** A PR inherits the **highest risk tier** of any file/surface it touches. Unclassified surfaces default to **T2 (Medium)**.

---

## 1. Risk Tier Definitions

| Tier | Risk Level | Blast Radius | Minimum Approvals | Merge Strategy | PR Template |
|---|---|---|---:|---|---|
| **T0** | Critical | Auth, tenant isolation, crypto, secrets, billing/ledger, CI/CD, destructive DB DDL, governance/MCP boundaries | `2` (incl. specialized owner + Security/DB/Infra) | Protected branch, squash/linear, staged canary + explicit rollback plan | [security.md](../../../automation/github/pull-request-templates/security.md) / [migration.md](../../../automation/github/pull-request-templates/migration.md) |
| **T1** | High | Core domain APIs, RBAC config, additive schema migrations, payments/webhooks, native mobile release/signing, infra/Docker | `2` (domain owner + senior reviewer) | Protected branch, all checks green, staged rollout or flag | [feature.md](../../../automation/github/pull-request-templates/feature.md) / [hotfix.md](../../../automation/github/pull-request-templates/hotfix.md) |
| **T2** | Medium | Business UI flows, non-breaking API fields, background jobs, shared design-system components, 3D pipelines, dependency minor bumps | `1` (CODEOWNERS peer) | Protected branch, all checks green | [feature.md](../../../automation/github/pull-request-templates/feature.md) |
| **T3** | Low | Copy/docs, comments, isolated unit tests, non-runtime tooling configs, formatting-only diffs | `1` (peer; automated eligible only for pre-approved bot docs/changelog) | Standard CI checks green | [feature.md](../../../automation/github/pull-request-templates/feature.md) |

---

## 2. Changed Surface -> Governance Mapping

| Changed Surface | Risk Tier | Required Reviewers / Personas | Automated Gates | Manual Checks | Merge Rules |
|---|---|---|---|---|---|
| **Auth / Sessions / JWT / MFA / Password Hashing** (`/src/auth/`, `auth*`) | **T0** | Security Lead + Backend Lead (`.ai/agents/security.md`, `.ai/agents/backend.md`) | `lint`, `typecheck`, unit + auth integration tests, SAST, secret scan, negative authz suite | Token rotation/reuse detection, cookie flags (`Secure`, `HttpOnly`, `SameSite`), uniform error timing, CSRF coverage | `2` approvals; zero unresolved `BLOCKER`/`HIGH`; no self-merge; Security Lead sign-off mandatory |
| **Tenant Isolation / RLS / Authorization Policies** (`policies/`, RBAC/ABAC) | **T0** | Security Lead + Database Architect + Domain Owner | Cross-tenant negative tests, SQL/RLS policy tests, `security-scan` | Default-deny verified, no client-supplied `tenantId`/`role`, cache/storage/queue keys tenant-scoped | `2` approvals; cross-tenant test proof attached; rollback verified |
| **Billing / Payments / Double-Entry Ledger / Tax** (`/src/billing/`, `/src/ledger/`, `/src/payments/`) | **T0** | Billing Owner + Finance/Domain Lead + Security Lead | Decimal/minor-unit invariants, idempotency tests, webhook signature tests, reconciliation tests | No IEEE-754 floats, balanced immutable entries, idempotency keys on mutating POSTs, PCI scope unchanged | `2` approvals; staged rollout behind flag; ledger invariance verified |
| **Database Schema & Migrations** (`db/migrations/`, `prisma/`, `drizzle/`, `sql/`) | **T0** (destructive/lock) / **T1** (additive) | Database Architect + SRE / Backend Lead | Migration up/down dry-run, lock-timeout check, schema diff, `EXPLAIN` for new hot queries | Expand-contract compliance, `NOT NULL`/`FK`/`UNIQUE`/`CHECK` constraints, FK & tenant indexes, backfill batching | T0: `2` approvals + PITR verified + deploy runbook; T1: `2` approvals + reversible `down` tested |
| **CI/CD Workflows / Supply Chain / Secrets / IaC** (`.github/workflows/`, `docker/`, `terraform/`, `k8s/`) | **T0** | Platform Infra + Security Lead | Workflow YAML lint, pinned SHA/digest audit, container/IaC scan, secret scan, `audit-deps` | Least-privilege workflow `permissions`, OIDC over static keys, no untrusted script eval, rollback intact | `2` approvals; Security Lead required; no workflow trigger privilege escalation |
| **AI Governance / MCP Server Permissions** (`/AGENTS.md`, `mcp/`, `.ai/security/`) | **T0** | Platform Maintainers + Security Lead | JSON/schema validation, repo link validation, policy lint | Least-privilege tool scopes, secret redaction, prompt-injection boundaries | `2` approvals; ADR required for permission expansion |
| **Public API Contracts / OpenAPI / Webhooks** (`/api/`, `openapi*`, `webhooks*`) | **T1** | Backend Lead + API Consumer Owner | OpenAPI contract test, schema validation, rate-limit test, error payload (RFC 9457) check | Backward compatibility, cursor pagination, no stack/SQL leaks, webhook HMAC + replay window | `2` approvals; version bump or deprecation window if breaking |
| **PHP / Laravel Core Services** (`/services/php/`, `app/Http/`, `composer.*`) | **T1** | PHP Lead + Security Reviewer (for input/PDO/auth) | PHPStan/Psalm, PHP CS Fixer, PHPUnit/Pest, `composer audit` | `declare(strict_types=1);`, bound PDO/Eloquent queries, FormRequest validation, policy gates | `2` approvals on auth/data/composer; `1` on isolated internal logic |
| **Mobile Native Config / Signing / Deep Links** (`/ios/`, `/android/`, `app.json`, `eas.json`) | **T1** | Mobile Lead + Platform Infra | Typecheck, RN test suite, dependency audit, EAS/native build check | Secure storage (`Keychain`/`Keystore`/`SecureStore`), deep-link allowlist, store permissions audit | `2` approvals; release checklist attached ([react-native-release.md](../../../checklists/react-native-release.md)) |
| **Frontend Feature UI / Forms / State** (`/apps/web/`, `/src/components/`) | **T2** | Frontend Lead / Design System (for `packages/ui/`) | `lint`, `typecheck`, component/E2E tests, a11y lint, bundle budget check | Loading/empty/error/success states, keyboard nav, WCAG 2.2 AA contrast, no `dangerouslySetInnerHTML` | `1` approval (`2` if auth client state or checkout/billing UI) |
| **3D / WebGL / R3F Scenes & Assets** (`three-d/`, `*.glb`/`*.gltf`) | **T2** | Frontend/3D Lead | Build + asset size budget, TypeScript check, visual smoke check | Geometry/material/texture disposal, DPR cap, draw-call budget, reduced-motion + non-WebGL fallback | `1` approval; [threejs-performance.md](../../../checklists/threejs-performance.md) passed |
| **Background Jobs / Queues / Cron** (`jobs/`, `workers/`) | **T1** (financial/tenant) / **T2** (non-critical) | Backend Lead (+ DB/Billing if stateful) | Unit + idempotency + retry/DLQ tests | Tenant context in payload, bounded concurrency, poison-message handling, structured redacted logs | Tier-matching approval count; alert threshold confirmed |
| **Dependency Upgrades** (`package.json`, `composer.json`, lockfiles) | **T1** (major/runtime/crypto) / **T2** (minor/patch) | Service Owner (+ Security Lead if CVE or crypto/auth pkg) | `audit-deps`, full test matrix, reproducible build, lockfile integrity | Changelog/breaking-change check, license compatibility, zero unrelated lockfile churn | Wait for full CI; CVE fixes expedited per SLA |
| **Documentation / ADRs / Tests Only** (`docs/`, `*.md`, `*.test.*`) | **T3** | Owning Team Peer / Technical Writer (for public docs) | Link check, Markdown lint, affected test suite | Technical accuracy, no secrets/PII in screenshots/logs, links valid | `1` approval; auto-merge forbidden for governance/security docs |

---

## 3. Severity-Based Review Blocking Policy

| Finding Severity | Merge Effect | Required Resolution |
|---|---|---|
| `BLOCKER` | Hard block | Must fix and re-verify before merge; no waiver for security/data loss/tenant leak. |
| `HIGH` | Hard block | Must fix before merge (except time-bounded `<= 14d` Security+Eng Lead waiver on non-exploit findings). |
| `MEDIUM` | Conditional | Fix in PR preferred; may defer only with linked tracked ticket and owner SLA. |
| `LOW` | Non-blocking | Optional in PR; log if recurring pattern. |
| `NIT` | Non-blocking | Author discretion; never block urgent hotfix or release. |

---

## 4. Universal Automation Pipeline Links

- Pre-commit & PR hygiene: [pre-commit.md](../../../checklists/pre-commit.md) · [pre-pr.md](../../../checklists/pre-pr.md) · [pr-checklist.md](../../../.ai/templates/pr-checklist.md)
- CI scripts: [lint-all.ps1](../../../automation/scripts/lint-all.ps1) · [run-tests.ps1](../../../automation/scripts/run-tests.ps1) · [security-scan.ps1](../../../automation/scripts/security-scan.ps1) · [audit-deps.ps1](../../../automation/scripts/audit-deps.ps1) · [build-all.ps1](../../../automation/scripts/build-all.ps1)
- AI review workflow & role guidance: [ai-review-workflow.md](../../../ai-ecosystem/agents/ai-review-workflow.md) · [capability-matrix.md](../../../ai-ecosystem/agents/capability-matrix.md) · [reviewer.md](../../../.ai/agents/reviewer.md) · [security.md](../../../.ai/agents/security.md)

**Related Instruments:** [../decision-trees/incident-and-release-decision-tree.md](../decision-trees/incident-and-release-decision-tree.md) · [./domain-compliance-matrix.md](./domain-compliance-matrix.md)
