# Reusable Automation Scripts (`automation/scripts/`)

Cross-platform, enterprise-grade PowerShell, Bash, and zero-dependency Node.js automation scripts for **Enterprise Developer OS**.

> **Parent Index:** [../README.md](../README.md) · **Core Baseline Scripts:** [../../scripts/README.md](../../scripts/README.md) (untouched from Modules 1-5)

---

## Safety & Compatibility Contract

- **PowerShell (`.ps1`):** `Set-StrictMode -Version Latest`, `$ErrorActionPreference = 'Stop'`, `[CmdletBinding()]`, Windows PowerShell 5.1 **and** PowerShell 7+ compatible syntax (no `??`, no `&&`, CRLF line endings, ASCII-safe text).
- **Bash (`.sh`):** `#!/usr/bin/env bash`, `set -euo pipefail`, LF line endings, safe quoting, compatible with macOS Bash 3.2+ and Linux Bash 4/5+.
- **Node.js (`.mjs`):** Zero external npm dependencies, pure standard library, Node.js 20+ and 22+ compatible.
- **Zero-Leak Secrets:** Database scripts never pass passwords on CLI arguments (`PGPASSWORD`, `MYSQL_PWD`, ephemeral mode-600 YAML config for MongoDB, parsed `PG*` process env vars for Postgres `DATABASE_URL`). `validate-env.mjs` never prints secret values.
- **Explicit Safety Gates:** Mutating database restores require both SHA-256 checksum verification and `-ConfirmRestore` / `--confirm`. Destructive/mutating workflows support `-WhatIf` / `--dry-run`.

---

## Script Catalog & Cross-Platform Usage

| Purpose | PowerShell (Windows / 7+) | Bash (macOS / Linux) | Node.js (Cross-Platform) |
|---|---|---|---|
| Update OS safely & validate | [`update-os.ps1`](./update-os.ps1) | [`update-os.sh`](./update-os.sh) | - |
| Backup DB (`postgres`, `mysql`, `mongo`) + SHA-256 | [`backup-db.ps1`](./backup-db.ps1) | [`backup-db.sh`](./backup-db.sh) | - |
| Verify SHA-256 & restore DB (confirm gate) | [`restore-db.ps1`](./restore-db.ps1) | [`restore-db.sh`](./restore-db.sh) | - |
| Validate `.env` vs `.env.example` (no value leaks) | - | - | [`validate-env.mjs`](./validate-env.mjs) |
| Security scan (`gitleaks`, `semgrep`, `trivy` + fallback) | [`security-scan.ps1`](./security-scan.ps1) | [`security-scan.sh`](./security-scan.sh) | - |
| Dependency audit (`pnpm`, `npm`, `composer`) | [`audit-deps.ps1`](./audit-deps.ps1) | [`audit-deps.sh`](./audit-deps.sh) | - |
| Format (`Prettier`, `Biome`, `Pint`) | [`format-all.ps1`](./format-all.ps1) | [`format-all.sh`](./format-all.sh) | - |
| Lint (`ESLint`, `Biome`, `PHPStan`, `validate-repo.mjs`) | [`lint-all.ps1`](./lint-all.ps1) | [`lint-all.sh`](./lint-all.sh) | - |
| Run tests (`Vitest`, `Jest`, `Pest`, `PHPUnit`, `Playwright`, `Maestro`) | [`run-tests.ps1`](./run-tests.ps1) | [`run-tests.sh`](./run-tests.sh) | - |
| Build & config check (Node, TS, Next.js, Composer, Docker) | [`build-all.ps1`](./build-all.ps1) | [`build-all.sh`](./build-all.sh) | - |
| SemVer version bump (`patch`/`minor`/`major`/`prerelease`) | - | - | [`bump-version.mjs`](./bump-version.mjs) |
| Conventional Commits changelog generator | - | - | [`generate-changelog.mjs`](./generate-changelog.mjs) |
| Conventional Commit message validator | - | - | [`check-commit.mjs`](./check-commit.mjs) |

---

## Quick Examples

### Repository Update & Quality Gates

```powershell
# PowerShell
./automation/scripts/update-os.ps1 -Pull -WhatIf
./automation/scripts/security-scan.ps1 -Staged
./automation/scripts/audit-deps.ps1 -AuditLevel high
./automation/scripts/format-all.ps1 -Check
./automation/scripts/lint-all.ps1
./automation/scripts/run-tests.ps1
./automation/scripts/build-all.ps1
```

```bash
# Bash
./automation/scripts/update-os.sh --pull --dry-run
./automation/scripts/security-scan.sh --staged
./automation/scripts/audit-deps.sh --level high
./automation/scripts/format-all.sh --check
./automation/scripts/lint-all.sh
./automation/scripts/run-tests.sh --include-e2e
./automation/scripts/build-all.sh
```

### Database Backup & Restore

Set credentials in environment variables (`PGHOST`/`PGUSER`/`PGDATABASE`/`PGPASSWORD` or `DATABASE_URL`; `MYSQL_DATABASE`/`MYSQL_PWD`; `MONGODB_URI`). Never pass passwords as CLI flags.

```powershell
./automation/scripts/backup-db.ps1 -Engine postgres -OutputDir ./backups -WhatIf
./automation/scripts/restore-db.ps1 -Engine postgres -BackupFile ./backups/postgres-20260101T000000Z.dump -WhatIf
./automation/scripts/restore-db.ps1 -Engine postgres -BackupFile ./backups/postgres-20260101T000000Z.dump -ConfirmRestore
```

```bash
./automation/scripts/backup-db.sh --engine postgres --output-dir ./backups --dry-run
./automation/scripts/restore-db.sh --engine postgres --backup ./backups/postgres-20260101T000000Z.dump --dry-run
./automation/scripts/restore-db.sh --engine postgres --backup ./backups/postgres-20260101T000000Z.dump --confirm
```

### Environment, Release, Changelog & Commit Checks (Node.js 20+/22+)

```bash
node ./automation/scripts/validate-env.mjs --example .env.example --env .env
node ./automation/scripts/bump-version.mjs --dry-run patch --file package.json
node ./automation/scripts/generate-changelog.mjs --version 1.1.0 --dry-run
node ./automation/scripts/check-commit.mjs --message "feat(ci): add label sync"
```

Optional enterprise config files consumed automatically when present:
- `../configs/changelog.config.json` (used by `generate-changelog.mjs`)
- `../configs/commitlint.enterprise.json` (used by `check-commit.mjs`)

---

## Exit Codes

| Code | Meaning |
|---|---|
| `0` | Success (or clean skip when optional tools/lockfiles are absent) |
| `1` | Validation, scan, audit, lint, test, build, or checksum failure |
| `2` | Invalid CLI usage, missing required argument/file, or missing confirmation gate |
