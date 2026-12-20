# Versioning Standards

> **Base Contract:** [base-contract.md](./base-contract.md).  
> **Scope:** Libraries, applications, REST APIs, database schemas, events, containers, and mobile binaries.

---

## 1. Semantic Versioning (SemVer 2.0.0)

Format: `MAJOR.MINOR.PATCH[-prerelease][+build]`

| Increment | Trigger | Example |
|---|---|---|
| `MAJOR` | Breaking API/contract/schema/CLI change requiring caller updates | Remove field, tighten validation, rename endpoint, drop Node/PHP version |
| `MINOR` | Backward-compatible new capability or optional field | New endpoint, new optional query param, new event type |
| `PATCH` | Backward-compatible bug fix, perf fix, or security patch | Fix tax rounding, patch CVE, correct index |
| `-alpha.N` / `-rc.N` | Pre-release artifacts only (never promoted silently to prod `latest`) | `2.1.0-rc.1` |

---

## 2. Surface-Specific Versioning Rules

1. **REST APIs (`MUST`):** Version explicitly in URI prefix (`/api/v1/...`). Additive optional response fields are non-breaking; clients `MUST` ignore unknown fields. Breaking changes require `/api/v2/...` plus `Deprecation` and `Sunset` HTTP headers (`RFC 8594` / `draft-ietf-httpapi-deprecation-header`) with documented migration window (minimum 90 days for external clients).
2. **Domain Events & Webhooks (`MUST`):** Include immutable `eventVersion` (e.g., `invoice.issued.v1`). Consumers handle older versions during rollout drain; breaking schema changes emit `.v2` concurrently.
3. **Database Migrations (`MUST`):** Prefix sequentially with UTC timestamp (`YYYYMMDDHHMMSS_<imperative_slug>.sql`), never mutable integer sequences that collide across parallel branches.
4. **Containers (`MUST`):** Tag production images with immutable Git SHA and/or SemVer (`app:1.4.2`, `app:sha-<12hex>`) and deploy by digest (`@sha256:...`). `MUST NOT` deploy mutable `:latest` tags to production.
5. **Mobile Apps (`MUST`):** Maintain human SemVer (`version`: `2.3.0`) AND strictly monotonic OS build number (`versionCode` / `buildNumber`). Enforce fingerprint/runtime compatibility before shipping OTA updates.
6. **Packages & Repos (`MUST`):** Pin runtime versions (`.nvmrc`, `engines`, `platform.php`) and commit exact lockfiles (`pnpm-lock.yaml`, `composer.lock`).

---

## 3. Breaking Change Classification

| Change | Breaking? | Required Handling |
|---|---|---|
| Add nullable DB column / optional API field | No | Ship directly |
| Make optional request field required | **Yes** | New API version or dual-accept transition |
| Rename/remove response JSON property | **Yes** | Keep alias until sunset date |
| Change enum semantics or money unit (`dollars` → `cents`) | **Yes** | Mandatory major API/event version |
| Tighten error status code from `200` (bug) to `422` | Possibly | Document in release notes & notify integrators |

---

## 4. Verification Gate
- **Automated:** `oasdiff` / OpenAPI breaking-change check in CI, `commitlint` Conventional Commit types driving SemVer calculation, `cut-release.ps1` tag checks.
- **Manual PR Gate:** Breaking changes carry `BREAKING CHANGE:` footer and migration notes.

## Cross-References
- [./api-standards.md](./api-standards.md) · [./commit-conventions.md](./commit-conventions.md) · [./release-standards.md](./release-standards.md) · [../react-native/advanced/release.md](../react-native/advanced/release.md)
