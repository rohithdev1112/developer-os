# Hardened Docker & Compose Blueprints

Production-grade, security-hardened container blueprints for **Enterprise Developer OS**. Every Dockerfile uses multi-stage builds, non-root runtime users, explicit healthchecks, and zero baked-in secrets.

## Inventory

### Dockerfiles & Ignore Templates

| File | Stack | Runtime User | Port | Notes |
|---|---|---|---|---|
| [node-api.Dockerfile](./node-api.Dockerfile) | Node.js 22 / Express / MERN API | `node` (UID 1000) | `4000` | Multi-stage Alpine, `tini` PID 1, `node -e` healthcheck |
| [nextjs.Dockerfile](./nextjs.Dockerfile) | Next.js App Router (`output: "standalone"`) | `nextjs` (UID 1001) | `3000` | Multi-stage Alpine, telemetry off, minimal standalone runtime |
| [php-fpm.Dockerfile](./php-fpm.Dockerfile) | PHP 8.3+ / Laravel / Clean PHP | `appuser` (UID 1000) | `9000` | Multi-stage Alpine, hardened `php.ini`, OPcache prod config |
| [nginx.conf](./nginx.conf) | Reverse Proxy / Static / FastCGI | Non-root friendly | `8080` | Security headers, rate limiting, JSON logs, hidden-file block |
| [dockerignore.node](./dockerignore.node) | Copy to project root as `.dockerignore` | — | — | Excludes `.env*`, secrets, `node_modules`, `.next`, tests, `.git` |
| [dockerignore.php](./dockerignore.php) | Copy to project root as `.dockerignore` | — | — | Excludes `.env*`, secrets, `vendor`, logs, caches, tests, `.git` |

### Docker Compose Stacks & Standalone Data Services

| File | Stack / Services | Exposed Ports (Localhost Only) |
|---|---|---|
| [docker-compose.mern.yml](./docker-compose.mern.yml) | API + Nginx + MongoDB 7 + Redis 7 | `127.0.0.1:${NGINX_HTTP_PORT:-8080}:8080` |
| [docker-compose.nextjs.yml](./docker-compose.nextjs.yml) | Next.js + Nginx + PostgreSQL 16 + Redis 7 | `127.0.0.1:${NGINX_HTTP_PORT:-8080}:8080` |
| [docker-compose.php.yml](./docker-compose.php.yml) | PHP-FPM 8.3 + Nginx + PostgreSQL 16 + Redis 7 (+ optional `worker` profile) | `127.0.0.1:${NGINX_HTTP_PORT:-8080}:8080` |
| [docker-compose.postgres.yml](./docker-compose.postgres.yml) | PostgreSQL 16 Alpine (`scram-sha-256`) | `127.0.0.1:${POSTGRES_PORT:-5432}:5432` |
| [docker-compose.mysql.yml](./docker-compose.mysql.yml) | MySQL 8.4 (`utf8mb4`, hardened flags) | `127.0.0.1:${MYSQL_PORT:-3306}:3306` |
| [docker-compose.redis.yml](./docker-compose.redis.yml) | Redis 7 Alpine (auth, AOF, dangerous commands disabled) | `127.0.0.1:${REDIS_PORT:-6379}:6379` |

### Hardening Reference

- [security-hardening.md](./security-hardening.md) — Production hardening guide covering CIS Docker Benchmark controls, digest pinning, capabilities, read-only rootfs, network isolation, and scanning.

## Usage

### 1. Copy Ignore Template to Your Project Root

```bash
# Node.js / Next.js projects
cp docker/dockerignore.node .dockerignore

# PHP / Laravel projects
cp docker/dockerignore.php .dockerignore
```

### 2. Provide Required Environment Variables (`.env`)

All Compose files fail fast using `${VAR:?...}` when required secrets are missing. Create a local, git-ignored `.env` from your project's `.env.example` — **never commit `.env`**.

| Variable | Used By | Purpose |
|---|---|---|
| `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD` | `nextjs`, `php`, `postgres` | PostgreSQL credentials |
| `MYSQL_DATABASE`, `MYSQL_USER`, `MYSQL_PASSWORD`, `MYSQL_ROOT_PASSWORD` | `mysql` | MySQL credentials |
| `MONGO_INITDB_ROOT_USERNAME`, `MONGO_INITDB_ROOT_PASSWORD`, `MONGO_DB` | `mern` | MongoDB credentials |
| `REDIS_PASSWORD` | `mern`, `nextjs`, `php`, `redis` | Redis AUTH password |
| `JWT_SECRET` | `mern` | API JWT signing key (use >= 32 random bytes) |
| `APP_KEY` | `php` | Laravel/PHP encryption key |
| `NEXT_PUBLIC_APP_URL` | `nextjs` | Public canonical origin |

### 3. Validate & Run

```bash
# Validate Compose syntax without starting containers
docker compose -f docker/docker-compose.nextjs.yml config --quiet

# Start standalone PostgreSQL for local development
docker compose -f docker/docker-compose.postgres.yml up -d

# Start PHP stack including optional queue worker profile
docker compose -f docker/docker-compose.php.yml --profile worker up -d --build
```

## Notes

- Base images use explicit version tags with comments reminding teams to pin immutable SHA256 digests (`@sha256:...`) in production registries.
- Database and Redis ports bind strictly to `127.0.0.1` so they are never exposed accidentally on public interfaces.
- Back-end data networks use `internal: true` to isolate databases and caches from external egress.
- Validate Dockerfiles locally with `hadolint` and scan images with `trivy image` before deploying.
