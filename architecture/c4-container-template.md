# C4 Level 2 — Container Template

> Copy into `docs/architecture/c4-container.md`. Each container is an independently runnable deployable unit or data store. Include protocol, auth, data ownership, and runtime constraints.

- **System Name:** `[System Name]`
- **Deployment Target:** `[Kubernetes / ECS / Fly.io / VM + Docker Compose / Managed PaaS]`
- **Environment Parity:** `[local | staging | production]`
- **Last Reviewed:** `[YYYY-MM-DD]`

---

## 1. Container Diagram

```mermaid
flowchart TB
    subgraph Clients["Client Layer"]
        web["Web App (Next.js App Router / SSR + CSR)"]
        mobile["Mobile App (React Native / Expo + SQLite)"]
    end

    subgraph Edge["Edge / DMZ"]
        waf["CDN + WAF + TLS 1.3 Termination"]
    end

    subgraph Compute["Application Containers (Private Subnet)"]
        api["Core API Service (Node.js TS / PHP 8.3 Laravel)"]
        worker["Async Worker (Queue Consumer + Outbox Relay)"]
        scheduler["Cron / Scheduler (Leader-Elected Jobs)"]
    end

    subgraph Data["Data Stores (Private Subnet, Encrypted at Rest)"]
        pg[("Primary DB (PostgreSQL 16/17 + RLS)")]
        redis[("Redis 7+ (Cache, Rate Limits, Locks)")]
        mq[["Message Broker (SQS / RabbitMQ / Redis Streams)"]]
        obj[("Object Storage (S3 / R2, Pre-Signed URLs)")]
    end

    ext["External Providers (IdP / PSP / Email / Tax)"]

    web -- "HTTPS + HttpOnly Cookie" --> waf
    mobile -- "HTTPS + Bearer / DPoP" --> waf
    waf -- "Private HTTP/2 or mTLS" --> api

    api -- "Parameterized SQL + Tenant GUC" --> pg
    api -- "Cache / Rate Limit / Idempotency" --> redis
    api -- "Pre-signed PUT/GET" --> obj
    api -- "OIDC / Webhook Verify" --> ext

    scheduler -- "Enqueue Idempotent Job" --> mq
    worker -- "Poll / Ack + DLQ" --> mq
    worker -- "Outbox Poll & Update" --> pg
    worker -- "Outbound API (timeout + retry)" --> ext
    worker -- "Distributed Lock" --> redis

    pg -. "WAL Archiving / PITR" .-> obj
```

---

## 2. Container Inventory

| Container | Technology | Scaling Axis | Stateless? | Exposed Externally? | Auth / Isolation |
|---|---|---|---|---|---|
| `web` | `[Next.js 15 / React 19]` | Horizontal (RPS / SSR CPU) | Yes | Via CDN/WAF | `HttpOnly; Secure; SameSite=Lax` cookies, strict CSP |
| `mobile` | `[React Native / Expo]` | Client devices | Local offline cache | N/A | Short-lived access token + Keychain/SecureStore refresh |
| `api` | `[Node 22 + Express/Fastify or PHP 8.3 + Laravel]` | Horizontal (RPS / latency) | Yes | Via WAF/Ingress only | JWT/session verification + server-side RBAC/ABAC + tenant context |
| `worker` | `[Node / PHP queue worker]` | Horizontal (queue depth / age) | Yes | No | Dedicated DB role, idempotent handlers, tenant context in payload |
| `scheduler` | `[Single leader / cron job]` | Singleton (leader lock) | Yes | No | Triggers jobs only; no heavy in-process work |
| `primary-db` | `[PostgreSQL 16/17]` | Vertical + read replicas | No | No (private SG) | TLS, PgBouncer pool, RLS, separate roles (`app_rw`, `migrator`, `ro`) |
| `redis` | `[Redis 7+]` | Cluster / Sentinel | Ephemeral | No (private SG) | ACL user, TLS, key prefix `{tenant_id}:...` |
| `broker` | `[SQS / RabbitMQ / Kafka]` | Managed / clustered | Durable queue | No | Least-privilege IAM, encryption, DLQ configured |
| `object-store` | `[S3 / GCS / R2]` | Managed | No | Pre-signed URLs only | Tenant-prefixed keys, SSE-KMS, malware scan on uploads |

---

## 3. Data Ownership & Communication Contracts

| Caller → Callee | Protocol | Sync/Async | Contract Format | Timeout | Retry Policy | Auth |
|---|---|---|---|---|---|---|
| `web` → `api` | HTTPS / REST | Sync | OpenAPI 3.1 + RFC 9457 | 10 s | GET only, max 2 | Cookie + CSRF token |
| `api` → `primary-db` | TCP/TLS (PgBouncer) | Sync | SQL (migrations versioned) | 5 s statement timeout | No blind write retry | Scoped DB role |
| `api` → `broker` (via outbox) | Worker relay | Async | JSON Schema v1 (`event_id`, `tenant_id`, `occurred_at`) | 5 s | Exponential + DLQ after 5 | IAM / ACL |
| `worker` → `psp` | HTTPS | Async | Vendor API + `Idempotency-Key` | 15 s | Retry 5xx/429 only | Secret vault API key |

---

## 4. Network & Failure Isolation Zones

- **Ingress Rules:** Only CDN/WAF talks to load balancer; zero direct public IPs on databases, Redis, workers, or admin endpoints.
- **Egress Controls:** Allowlist outbound HTTPS to approved external domains (prevents SSRF exfiltration to cloud metadata `169.254.169.254` or internal CIDRs).
- **Resource Limits:** Explicit CPU/memory requests & limits, container read-only root filesystem, non-root UID, health (`/health/live`) vs readiness (`/health/ready`) probes.
- **Degradation Behavior:**
  - Redis unavailable → Fail open for non-security read cache; fail **closed** for distributed locks, auth revocation checks, and payment idempotency (fallback to DB unique constraint).
  - Queue lag > SLO → Autoscale workers; alert on DLQ depth > 0.
  - Primary DB failover → PgBouncer pauses/reconnects; RPO/RTO documented in [`../checklists/disaster-recovery.md`](../checklists/disaster-recovery.md).
