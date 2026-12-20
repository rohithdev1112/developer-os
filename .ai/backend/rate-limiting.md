# Rate Limiting, Quotas & Abuse Protection Standard

> **Scope:** Distributed HTTP throttling, tenant fairness, brute-force defense, AI/expensive endpoint budgets, and gateway layering.  
> **Companion Specs:** [api-design.md](./api-design.md) · [auth.md](./auth.md) · [caching.md](./caching.md) · [multi-tenancy.md](./multi-tenancy.md)

---

## 1. Layered Defense Architecture

1. **Edge / WAF / CDN (Layer 1):** IP reputation, DDoS absorption, TLS/SYN flood mitigation, bot challenge on public forms.
2. **API Gateway / Reverse Proxy (Layer 2):** Coarse connection limits, per-IP request rate ceiling, request body/header limits, slow-loris timeouts.
3. **Application Distributed Limiter (Layer 3 — Redis Atomic Lua):** Fine-grained limits keyed by `tenantId`, `userId`, `apiKeyId`, `routeClass`, and composite `email+ip` for auth endpoints.
4. **Business Quota Layer (Layer 4 — PostgreSQL):** Monthly plan entitlements (invoices/mo, seats, API calls/mo, AI tokens/mo) enforced atomically against subscription state.

---

## 2. Algorithm Selection

| Algorithm | Best For | Tradeoffs |
|---|---|---|
| **Token Bucket** | General API traffic allowing short legitimate bursts (page loads firing 10 parallel requests). | Low memory (2 fields/key); standard choice. |
| **Sliding Window Counter** | Strict per-minute/hour fairness without boundary double-bursting. | Very low memory; accurate approximation. |
| **Fixed Window** | Daily/monthly quotas and coarse abuse gates. | Simple, but susceptible to 2x edge burst. |
| **Concurrency Semaphore** | Expensive exports, PDF renders, LLM/AI calls, DB-heavy search. | Caps simultaneous in-flight slots regardless of duration. |

Always execute Redis check-and-decrement inside an **atomic Lua script** (or `rate-limiter-flexible` backed by Redis) to avoid TOCTOU races across horizontal replicas.

---

## 3. Baseline Tier Policy

| Route Class | Key Scope | Limit | Algorithm | Failure Mode (Redis Down) |
|---|---|---|---|---|
| Login / Token refresh | `ip` + `sha256(email)` | 10/min per IP, 5/15m per account | Sliding Window | **Fail closed** (or strict in-memory per-pod cap) |
| Password reset / OTP send | `ip` + `sha256(email)` | 3/15m per account, 10/hr per IP | Sliding Window | **Fail closed** |
| Public lead/contact forms | `ip` + Turnstile/CAPTCHA | 5/10m per IP | Sliding Window | **Fail closed** |
| Authenticated read API | `tenantId` + `userId` | 300/min burst 60 (plan-tiered) | Token Bucket | **Fail open** with in-memory fallback + P1 alert |
| Authenticated write API | `tenantId` + `userId` | 60/min burst 20 | Token Bucket | **Fail open** with in-memory fallback + P1 alert |
| Bulk / Export / PDF / Report | `tenantId` | 2 concurrent + 10/hr | Concurrency + Fixed | **Fail closed** |
| Webhooks (inbound trusted) | `provider` + `endpointId` | High ceiling (e.g., 1000/s) + queue buffer | Token Bucket | Accept & enqueue (never drop verified events) |

---

## 4. Standard Response Headers & Body

Emit IETF draft `RateLimit-*` headers on throttled and normal authenticated responses:
```http
HTTP/1.1 429 Too Many Requests
Content-Type: application/problem+json; charset=utf-8
Retry-After: 23
RateLimit-Limit: 60
RateLimit-Remaining: 0
RateLimit-Reset: 23
```
Response body must use RFC 9457 (`code: "RATE_LIMIT_EXCEEDED"`). **Never** reveal internal bucket state, Redis keys, or exact account lockout existence on auth routes (return generic timing-safe responses).

---

## 5. Atomic Redis Sliding Window / Token Bucket Pattern

```ts
import type { Redis } from 'ioredis';

const TOKEN_BUCKET_LUA = `
local key = KEYS[1]
local capacity = tonumber(ARGV[1])
local refill_per_ms = tonumber(ARGV[2])
local now_ms = tonumber(ARGV[3])
local cost = tonumber(ARGV[4])
local ttl_ms = tonumber(ARGV[5])

local data = redis.call('HMGET', key, 'tokens', 'ts')
local tokens = tonumber(data[1])
local last_ts = tonumber(data[2])

if tokens == nil or last_ts == nil then
  tokens = capacity
  last_ts = now_ms
else
  local elapsed = math.max(0, now_ms - last_ts)
  tokens = math.min(capacity, tokens + (elapsed * refill_per_ms))
  last_ts = now_ms
end

local allowed = 0
local retry_after_ms = 0
if tokens >= cost then
  tokens = tokens - cost
  allowed = 1
else
  retry_after_ms = math.ceil((cost - tokens) / refill_per_ms)
end

redis.call('HMSET', key, 'tokens', tokens, 'ts', last_ts)
redis.call('PEXPIRE', key, ttl_ms)
return { allowed, math.floor(tokens), retry_after_ms }
`;

export interface RateLimitDecision {
  readonly allowed: boolean;
  readonly remaining: number;
  readonly retryAfterSeconds: number;
}

export class RedisRateLimiter {
  constructor(private readonly redis: Redis) {}

  async consume(params: {
    bucketKey: string;
    capacity: number;
    refillPerSecond: number;
    cost?: number;
  }): Promise<RateLimitDecision> {
    const cost = params.cost ?? 1;
    const refillPerMs = params.refillPerSecond / 1000;
    const ttlMs = Math.ceil((params.capacity / params.refillPerSecond) * 2000);
    const result = (await this.redis.eval(
      TOKEN_BUCKET_LUA,
      1,
      `rl:${params.bucketKey}`,
      params.capacity,
      refillPerMs,
      Date.now(),
      cost,
      ttlMs,
    )) as [number, number, number];

    return {
      allowed: result[0] === 1,
      remaining: result[1],
      retryAfterSeconds: result[2] > 0 ? Math.ceil(result[2] / 1000) : 0,
    };
  }
}
```

### Proxy IP Integrity
- Configure Express `app.set('trust proxy', <exact-hop-count-or-CIDR>)` — **never** `true` unconditionally, or attackers spoof `X-Forwarded-For` to bypass IP rate limits.
- Prefer `tenantId` over IP for authenticated SaaS traffic so corporate offices behind a single NAT are not unfairly penalized.

---

## 6. Operational Failure Modes

| Failure Mode | Mitigation |
|---|---|
| `X-Forwarded-For` spoofing bypasses IP limit | Pin `trust proxy` to exact load balancer hop count / trusted CIDRs. |
| Noisy neighbor exhausts shared API pool | Key buckets by `tenantId` AND global per-route concurrency caps. |
| Redis outage blocks entire API | Fail-open with bounded local in-memory fallback on general reads; fail-closed on auth/OTP/expensive ops. |
| Keyspace memory growth | Always set `PEXPIRE` on every rate-limit key inside the Lua script. |
| Auth enumeration via rate-limit difference | Hash identifier in key; apply uniform IP + account buckets and identical error copy. |
