# Automation Docker & Compose Blueprints

Complementary CI/build tooling, local observability, and full enterprise local-infrastructure templates extending the core Docker blueprints in [../../docker/README.md](../../docker/README.md).

> **Standards:** Strictly obeys [../../.ai/standards/docker-standards.md](../../.ai/standards/docker-standards.md) (`[DCK-1]`–`[DCK-9]`) and [../../docker/security-hardening.md](../../docker/security-hardening.md).

## Inventory

| File | Purpose | Services / Tooling | Security Posture |
|---|---|---|---|
| [./Dockerfile.react-native-tools](./Dockerfile.react-native-tools) | Multi-stage non-root CI/build tools image | Node.js 22 LTS + pnpm 9 + Eclipse Temurin JDK 17 + CLI utilities | Non-root `node` (UID 1000), `tini` PID 1, zero secrets in layers |
| [./docker-compose.observability.yml](./docker-compose.observability.yml) | Local observability stack | OpenTelemetry Collector + Prometheus + Grafana | Non-root users, `read_only: true`, `cap_drop: ["ALL"]`, `no-new-privileges`, `127.0.0.1` binds |
| [./docker-compose.full-enterprise.yml](./docker-compose.full-enterprise.yml) | Full local enterprise infra | PostgreSQL 16 + Redis 7 + Mailpit + MinIO | `${VAR:?...}` fail-fast secrets, `internal: true` network, `cap_drop: ["ALL"]`, healthchecks, resource limits |

## Required Environment Variables

Create a local, git-ignored `.env` file before starting Compose stacks (never commit `.env`).

### `docker-compose.observability.yml`

| Variable | Required | Default | Purpose |
|---|---|---|---|
| `GRAFANA_ADMIN_USER` | Yes | — | Grafana initial admin username |
| `GRAFANA_ADMIN_PASSWORD` | Yes | — | Grafana initial admin password |
| `OTEL_CONFIG_PATH` | No | `./otel-collector-config.yaml` | Path to local OTel Collector YAML config |
| `PROMETHEUS_CONFIG_PATH` | No | `./prometheus.yml` | Path to local Prometheus scrape config |
| `OTEL_GRPC_PORT` | No | `4317` | Loopback port for OTLP gRPC receiver |
| `OTEL_HTTP_PORT` | No | `4318` | Loopback port for OTLP HTTP receiver |
| `OTEL_HEALTH_PORT` | No | `13133` | Loopback port for OTel health check extension |
| `PROMETHEUS_PORT` | No | `9090` | Loopback port for Prometheus UI |
| `PROMETHEUS_RETENTION` | No | `15d` | TSDB retention window |
| `GRAFANA_PORT` | No | `3001` | Loopback port for Grafana UI |
| `GRAFANA_ROOT_URL` | No | `http://127.0.0.1:3001` | Grafana canonical local URL |

### `docker-compose.full-enterprise.yml`

| Variable | Required | Default | Purpose |
|---|---|---|---|
| `POSTGRES_DB` | Yes | — | PostgreSQL database name |
| `POSTGRES_USER` | Yes | — | PostgreSQL username |
| `POSTGRES_PASSWORD` | Yes | — | PostgreSQL password |
| `REDIS_PASSWORD` | Yes | — | Redis `AUTH` password (>= 32 random bytes recommended) |
| `MINIO_ROOT_USER` | Yes | — | MinIO root access key |
| `MINIO_ROOT_PASSWORD` | Yes | — | MinIO root secret key (min 8 chars) |
| `POSTGRES_PORT` | No | `5432` | Loopback port for PostgreSQL |
| `REDIS_PORT` | No | `6379` | Loopback port for Redis |
| `MAILPIT_SMTP_PORT` | No | `1025` | Loopback port for Mailpit SMTP |
| `MAILPIT_UI_PORT` | No | `8025` | Loopback port for Mailpit web UI |
| `MINIO_API_PORT` | No | `9000` | Loopback port for MinIO S3 API |
| `MINIO_CONSOLE_PORT` | No | `9001` | Loopback port for MinIO web console |
| `MINIO_UID` / `MINIO_GID` | No | `1000` | Host/volume UID/GID for non-root MinIO execution |

## Usage & Verification

```bash
# Build the React Native CI/tools image
docker build -f automation/docker/Dockerfile.react-native-tools -t developer-os/rn-tools:22-jdk17 .

# Lint Dockerfile and scan built image
hadolint automation/docker/Dockerfile.react-native-tools
trivy image --severity HIGH,CRITICAL developer-os/rn-tools:22-jdk17

# Validate Compose manifests (supply required env vars via .env)
docker compose -f automation/docker/docker-compose.observability.yml config --quiet
docker compose -f automation/docker/docker-compose.full-enterprise.yml config --quiet

# Start local enterprise infrastructure
docker compose -f automation/docker/docker-compose.full-enterprise.yml up -d
```

## Notes

- All base images use explicit version tags with comments reminding teams to pin immutable `@sha256:<digest>` digests in production/CI registries.
- When running `minio` as non-root (`1000:1000`), ensure any bind-mounted data directory is writable by `${MINIO_UID}:${MINIO_GID}`.
- Supply your own `otel-collector-config.yaml` and `prometheus.yml` (or override `OTEL_CONFIG_PATH` / `PROMETHEUS_CONFIG_PATH`) before running `docker-compose.observability.yml`.

## Cross-References

- [../../docker/README.md](../../docker/README.md)
- [../../docker/security-hardening.md](../../docker/security-hardening.md)
- [../../.ai/standards/docker-standards.md](../../.ai/standards/docker-standards.md)
