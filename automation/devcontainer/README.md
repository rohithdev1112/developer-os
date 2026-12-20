# Dev Container Presets & Sidecar Compose

Reusable, security-hardened Dev Container templates complementing the repository's primary Dev Container in [../../.devcontainer/README.md](../../.devcontainer/README.md).

> **Standards:** Follows [../../.ai/standards/docker-standards.md](../../.ai/standards/docker-standards.md) and [../../docker/README.md](../../docker/README.md).

## Inventory

| File | Stack / Purpose | Base / Services | Default Non-Root User |
|---|---|---|---|
| [./devcontainer.fullstack-db.json](./devcontainer.fullstack-db.json) | Fullstack Node.js 22 + PostgreSQL 16 + Redis 7 | Compose override (`app`, `postgres`, `redis`) | `node` |
| [./devcontainer.php.json](./devcontainer.php.json) | PHP 8.3+ + Composer 2 + Xdebug + Intelephense + DB clients | `mcr.microsoft.com/devcontainers/php:1-8.3-bookworm` + Node 22 feature | `vscode` |
| [./docker-compose.devcontainer.yml](./docker-compose.devcontainer.yml) | Compose v2 sidecar stack (`app`, PostgreSQL 16, Redis 7) | Localhost-bound DB & cache with healthchecks | `node` (app) |

## Preset Comparison

| Capability | Root `.devcontainer/devcontainer.json` | `devcontainer.fullstack-db.json` | `devcontainer.php.json` |
|---|---|---|---|
| Primary runtime | Node 22 + PHP 8.2 CLI + Gitleaks | Node 22 LTS + sidecar PG 16 / Redis 7 | PHP 8.3 + Xdebug 3 + Composer 2 + Node 22 |
| Sidecar services | None (standalone container) | PostgreSQL 16 + Redis 7 via Compose | None (pair with `../../docker/docker-compose.postgres.yml` or `mysql`) |
| DB extensions | SQLTools | SQLTools + PostgreSQL driver + Redis client | SQLTools + PG/MySQL drivers + Redis client |
| Security posture | `no-new-privileges`, `cap-drop=ALL`, non-root | `no-new-privileges`, `cap_drop: ["ALL"]`, `127.0.0.1` binds, healthchecks | `no-new-privileges`, `cap-drop=ALL`, non-root |

## Usage

### Fullstack Node + PostgreSQL + Redis Preset

Copy the preset and sidecar Compose file into your project's `.devcontainer/` directory:

```bash
mkdir -p .devcontainer
cp automation/devcontainer/devcontainer.fullstack-db.json .devcontainer/devcontainer.json
cp automation/devcontainer/docker-compose.devcontainer.yml .devcontainer/docker-compose.devcontainer.yml
```

Create a git-ignored `.devcontainer/.env` file with local-only credentials before reopening in the container (never commit `.env`):

```dotenv
POSTGRES_DB=app_dev
POSTGRES_USER=app_dev
POSTGRES_PASSWORD=CHANGE_ME_DEV_ONLY
REDIS_PASSWORD=CHANGE_ME_DEV_ONLY
```

### PHP 8.3+ Preset

```bash
mkdir -p .devcontainer
cp automation/devcontainer/devcontainer.php.json .devcontainer/devcontainer.json
```

Reopen the project in VS Code via **Dev Containers: Reopen in Container**.

## Hardening Rules

1. **Non-root execution:** Every preset runs as an unprivileged user (`node` or `vscode`). Never switch `remoteUser` to `root`.
2. **Least privilege:** All containers enforce `no-new-privileges:true` and drop `ALL` Linux capabilities; `postgres` adds back only the minimal set required by its entrypoint (`CHOWN`, `DAC_OVERRIDE`, `FOWNER`, `SETGID`, `SETUID`).
3. **Loopback-only ports:** Sidecar database and cache ports bind exclusively to `127.0.0.1` so they are never exposed on LAN or public interfaces.
4. **Zero committed secrets:** Secrets use `${VAR:?...}` fail-fast interpolation and never appear as hardcoded credentials in Compose or JSON files. Use `CHANGE_ME_DEV_ONLY` only in your git-ignored local `.env`.
5. **Healthchecks & isolation:** Sidecar services define explicit healthchecks, CPU/memory limits, and sit on an `internal: true` network (`devcontainer_internal`).
6. **Immutable pins:** Pin base images to `@sha256:<digest>` in regulated or shared team environments.

## Cross-References

- [../../.devcontainer/README.md](../../.devcontainer/README.md)
- [../../docker/README.md](../../docker/README.md)
- [../../docker/security-hardening.md](../../docker/security-hardening.md)
- [../../.ai/standards/docker-standards.md](../../.ai/standards/docker-standards.md)
