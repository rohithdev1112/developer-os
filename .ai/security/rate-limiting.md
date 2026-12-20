# Rate Limiting & Abuse Protection Specification

> **Standards:** OWASP API4:2023 (Unrestricted Resource Consumption), OWASP API6:2023 (Sensitive Business Flows), OWASP ASVS v4.0.3 V2.2 & V11.1.4.

---

## 1. Threat Vectors

- **Credential stuffing & brute force:** Automated login/MFA/password-reset attempts.
- **SMS/Email pumping (toll fraud):** Flooding OTP/verification endpoints causing massive telecom bills.
- **Scraping & enumeration:** High-rate crawling of sequential/searchable endpoints.
- **Denial of Service (Layer 7):** Flooding expensive queries (PDF export, search, Argon2 login, GraphQL nested aliases) to exhaust CPU/RAM/DB pools.
- **Distributed bypass:** Attackers rotate IPs to evade IP-only limits, or send spoofed `X-Forwarded-For` headers.
- **Fail-open bypass:** Redis outage silently disables all auth rate limits.

---

## 2. Recommended Baseline Limits

| Endpoint Class | Key Dimension | Limit (Adjust to Traffic Profile) | Algorithm |
|---|---|---|---|
| `POST /auth/login` | `ip` **AND** `normalizedEmail` | `10 / min` per IP; `5 / 15 min` per email+IP | Sliding window + exponential backoff |
| `POST /auth/mfa/verify` | `challengeToken` **AND** `userId` | `5` attempts max (invalidates challenge) | Hard counter |
| `POST /auth/password-reset` | `ip` **AND** `normalizedEmail` | `5 / hour` per IP; `3 / hour` per email | Sliding window |
| `POST /auth/otp/send` | `ip`, `phone/email`, `tenantId` | `3 / 10 min` per destination; `10 / hour` per IP | Fixed/sliding window + bot check |
| `POST /auth/signup` | `ip` (/24 or /48) | `5 / hour` per IP + invisible bot challenge | Sliding window |
| Standard API reads | `tenantId` + `actorId` (or API key) | `120–600 / min` per plan tier | Token bucket |
| Expensive search / export | `tenantId` + `actorId` | `10 / min` + concurrency cap (`2` active jobs) | Token bucket + semaphore |
| Coupon / promo validate | `ip` + `userId` | `10 / hour` | Sliding window |

---

## 3. Mandatory Headers & Response (`429 Too Many Requests`)

Always return standard rate-limit headers (RFC draft `RateLimit-*` / `Retry-After`) and RFC 9457 Problem Details:

```http
HTTP/1.1 429 Too Many Requests
Content-Type: application/problem+json
Retry-After: 42
RateLimit-Limit: 10
RateLimit-Remaining: 0
RateLimit-Reset: 42

{
  "type": "https://errors.example.com/rate-limit-exceeded",
  "title": "Too Many Requests",
  "status": 429,
  "detail": "Rate limit exceeded. Retry after 42 seconds."
}
```

---

## 4. Trusted Client IP & Atomic Redis Sliding Window (TypeScript)

**Never blindly trust `X-Forwarded-For`!** Configure your framework's trusted proxy hop count explicitly (e.g., `app.set('trust proxy', 1)` matching exact LB/CDN hops) so attackers cannot spoof `X-Forwarded-For: 1.2.3.4`.

```ts
import type Redis from 'ioredis';

// Atomic Redis Lua sliding-window counter — immune to multi-instance race conditions
const SLIDING_WINDOW_LUA = `
local key = KEYS[1]
local now = tonumber(ARGV[1])
local windowMs = tonumber(ARGV[2])
local maxRequests = tonumber(ARGV[3])
local member = ARGV[4]

redis.call('ZREMRANGEBYSCORE', key, 0, now - windowMs)
local count = redis.call('ZCARD', key)

if count >= maxRequests then
  local oldest = redis.call('ZRANGE', key, 0, 0, 'WITHSCORES')
  local retryAfterMs = windowMs
  if #oldest == 2 then
    retryAfterMs = math.max(1000, windowMs - (now - tonumber(oldest[2])))
  end
  return {0, 0, retryAfterMs}
end

redis.call('ZADD', key, now, member)
redis.call('PEXPIRE', key, windowMs)
return {1, maxRequests - count - 1, 0}
`;

export interface RateLimitResult {
  allowed: boolean;
  remaining: number;
  retryAfterSeconds: number;
}

export async function checkRateLimit(
  redis: Redis,
  params: { key: string; windowMs: number; maxRequests: number; failClosed?: boolean },
): Promise<RateLimitResult> {
  try {
    const now = Date.now();
    const member = `${now}-${Math.random().toString(36).slice(2, 10)}`;
    const res = (await redis.eval(
      SLIDING_WINDOW_LUA,
      1,
      `rl:${params.key}`,
      now,
      params.windowMs,
      params.maxRequests,
      member,
    )) as [number, number, number];

    return {
      allowed: res[0] === 1,
      remaining: Math.max(0, res[1]),
      retryAfterSeconds: Math.ceil(res[2] / 1000),
    };
  } catch (err) {
    // Fail CLOSED for auth/OTP/payment limits; optionally fall back to strict in-memory cap for read APIs
    if (params.failClosed ?? true) {
      return { allowed: false, remaining: 0, retryAfterSeconds: 30 };
    }
    throw err;
  }
}
```

### Multi-Tenancy Isolation
- Key authenticated API limits by `tenant:${tenantId}:actor:${actorId}` so one noisy tenant never exhausts another tenant's quota (noisy-neighbor defense).
- Apply IP limits at the edge WAF/CDN (Cloudflare, AWS WAF, Envoy) **in addition to** application-level principal limits.

---

## 5. Negative Test Cases

- [ ] Bursting `maxRequests + 5` parallel requests returns exactly `maxRequests` successes and `5` HTTP `429` responses with valid `Retry-After` (atomic check).
- [ ] Spoofing `X-Forwarded-For: 203.0.113.99` on each request does **not** bypass the rate limit.
- [ ] Simulating Redis disconnect causes auth/OTP limiter to **fail closed** (reject rather than unlimited access).
- [ ] Rotating IPs against the same victim email still trips the per-email login/OTP limiter.
- [ ] Tenant A hitting its API quota does **not** throttle Tenant B.

---

## 6. Audit Verification Items

- [ ] `trust proxy` explicitly configured to match deployed load balancer hop count.
- [ ] Distributed store (Redis/edge WAF) used — never process-local memory alone in multi-replica deployments.
- [ ] Auth, OTP, password reset, signup, coupon, and export endpoints have dedicated tighter limits.
- [ ] `ratelimit.exceeded` events logged and monitored for spike alerts.
