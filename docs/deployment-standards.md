# Deployment & Runtime Hardening Standards

Production infrastructure and container deployment standards covering immutable builds, hardened Dockerfiles, zero-downtime rollouts, Nginx/edge TLS, probes, and SLO alerting.

> Reference Dockerfiles and Compose stacks live under [`../docker/README.md`](../docker/README.md).

---

## 1. Container Security Baseline

Every production container image MUST meet these controls:
- **Multi-stage build:** Keep compilers, devDependencies, build caches, and git metadata out of the final runtime stage.
- **Minimal pinned base image:** Pin major/minor (and ideally `@sha256` digest) slim/distroless/alpine runtime images.
- **Non-root execution:** Run as explicit unprivileged UID/GID (`USER node`, `USER www-data`, or `USER 10001`).
- **Read-only root filesystem:** Mount only explicit ephemeral `/tmp` as writable `tmpfs`.
- **No secrets baked in images:** Never pass credentials via `ARG`/`ENV` in Dockerfiles or commit `.env` files. Inject at runtime from secret manager/orchestrator.
- **Drop Linux capabilities:** `cap_drop: [ALL]`, `security_opt: [no-new-privileges:true]`.
- **Vulnerability scan gate:** Scan final image with Trivy in CI; fail builds on unpatched Critical/High CVEs with available fixes.

---

## 2. Health, Readiness & Graceful Shutdown

| Endpoint | Purpose | Checks Included | Failure Effect |
|---|---|---|---|
| `GET /health/live` | Liveness probe | Process alive & event loop responsive (zero external calls!) | Restart container |
| `GET /health/ready` | Readiness probe | Primary DB reachable, required config/migrations OK, shuttingDown == false | Remove pod from load balancer |

- **Never** check external SaaS/PSP APIs inside `/health/live` or `/health/ready`—a third-party outage would cause cascading self-inflicted restarts across your entire fleet.
- **Graceful shutdown (`SIGTERM`):**
  1. Mark `ready = false` immediately.
  2. Wait brief drain delay (`5–10 s`) for load balancer propagation.
  3. Stop accepting new HTTP requests / stop polling new queue jobs.
  4. Finish in-flight requests/jobs cleanly (`<= 25 s`), close DB/Redis connections, flush telemetry, exit `0`.

---

## 3. Zero-Downtime Deployment Sequence

1. Run **backward-compatible (expand)** DB migration as a pre-deploy single job (never run migrations concurrently from every starting app pod!).
2. Start new container replicas alongside old ones; wait for `/health/ready`.
3. Shift traffic gradually (rolling / blue-green / canary).
4. Execute automated post-deploy smoke suite (auth health, critical read/write synthetic check).
5. Restart async queue workers gracefully so stale memory/code is recycled.
6. Retain previous immutable image digest locally/in registry for immediate rollback.

---

## 4. Edge / Nginx / TLS Hardening

- TLS 1.3 preferred, TLS 1.2 minimum; disable weak ciphers and redirect HTTP → HTTPS (`301`).
- Enforce request body limits (`client_max_body_size`), upstream connect/read timeouts, gzip/brotli compression for text assets (never compress secrets with reflected input).
- Rate-limit login, password reset, signup, and public webhook/API paths at the WAF/edge.
- Strip server identification (`server_tokens off;`, `proxy_hide_header X-Powered-By;`).
- Validate real client IP strictly against trusted reverse-proxy CIDRs (`trust proxy` set explicitly—never `true` unconditionally, which lets attackers spoof `X-Forwarded-For` and bypass rate limits).

---

## 5. Minimum Production Observability & SLO Alerts

Ship these alerts before calling any service production-ready:
- **Availability SLO burn-rate** (5xx ratio over short + long windows).
- **Latency SLO** (p95 / p99 above threshold).
- **Saturation** (CPU throttling, RAM near limit / OOMKills, DB connections > 80%, disk > 80%).
- **Async health** (queue oldest-message age rising, **DLQ depth > 0**).
- **Security anomalies** (spike in `401`/`403`, rate-limit hits, webhook HMAC failures).
- **Financial integrity** (unbalanced ledger alert, failed reconciliation variance > 0).

See [Production Launch Checklist](../checklists/production-launch.md) and [Runbook Template](./templates/runbook.md).
