# Performance: Load Testing, Stress Testing & Capacity Validation (k6)

> **Purpose:** Engineering standard for designing realistic load, stress, spike, and soak tests using Grafana k6, preventing synthetic false confidence, protecting production/third-party systems, and enforcing automated SLO thresholds.  
> **Companions:** [README.md](./README.md), [nodejs-api.md](./nodejs-api.md), [php-fpm.md](./php-fpm.md), [database-tuning.md](./database-tuning.md).

---

## 1. Five Core Test Profiles

| Profile | Shape | Goal |
|---|---|---|
| **Smoke** | 1–5 VUs, 1 min | Verify script correctness, zero errors, baseline latency (runs in PR/nightly CI) |
| **Load** | Ramp to expected peak RPS, hold 15–30 min | Validate SLOs (`P95`, `P99`, error rate) under normal peak traffic |
| **Stress** | Step up 1.5× → 2× → 4× peak until degradation | Find exact saturation ceiling, bottleneck component, and graceful degradation behavior |
| **Spike** | Instant jump (e.g., 10× RPS in 15s) | Verify autoscaling lag, rate limiters, circuit breakers, and queue absorption |
| **Soak / Endurance** | 70–80% peak load for 2–8 hours | Catch slow memory leaks, DB connection leaks, disk log fill, and FD exhaustion |

---

## 2. Production-Grade k6 Script Template

```js
// perf/k6/orders-load.js
import http from 'k6/http';
import { check, sleep } from 'k6';
import { Rate, Trend } from 'k6/metrics';

const BASE_URL = __ENV.BASE_URL; // e.g. https://staging.api.example.com
const API_TOKEN = __ENV.LOAD_TEST_TOKEN;

if (!BASE_URL || BASE_URL.includes('prod')) {
  throw new Error('Refusing to run load test without explicit non-production BASE_URL');
}

const errorRate = new Rate('business_errors');
const listLatency = new Trend('orders_list_duration', true);

export const options = {
  scenarios: {
    orders_peak: {
      executor: 'ramping-arrival-rate', // Open-model RPS pacing avoids coordinated omission!
      startRate: 10,
      timeUnit: '1s',
      preAllocatedVUs: 50,
      maxVUs: 300,
      stages: [
        { target: 50, duration: '2m' },
        { target: 100, duration: '5m' },
        { target: 100, duration: '10m' },
        { target: 0, duration: '1m' },
      ],
    },
  },
  thresholds: {
    http_req_failed: ['rate<0.005'],        // < 0.5% HTTP failures
    business_errors: ['rate<0.005'],
    orders_list_duration: ['p(95)<250', 'p(99)<600'],
  },
};

export default function () {
  const res = http.get(`${BASE_URL}/api/v1/orders?limit=25`, {
    headers: {
      Authorization: `Bearer ${API_TOKEN}`,
      Accept: 'application/json',
      'X-Load-Test': 'k6',
    },
    tags: { endpoint: 'orders_list' }, // Low-cardinality tag!
  });

  listLatency.add(res.timings.duration);
  const ok = check(res, {
    'status is 200': (r) => r.status === 200,
    'has items array': (r) => Array.isArray(r.json('items')),
  });
  errorRate.add(!ok);

  sleep(Math.random() * 0.5 + 0.25);
}
```

> **Why `arrival-rate` matters:** Closed-loop `vus` tests suffer from *coordinated omission* — when the server slows down, VUs wait longer before sending the next request, masking collapse! Arrival-rate executors sustain target RPS even as latency climbs.

---

## 3. Realism Rules (Avoid Useless Synthetic Tests)

1. **Test against production-sized data volumes.** Querying 100 rows gives wildly fake confidence; seed realistic row distributions across multiple tenants (including **1 large noisy tenant** + many small tenants).
2. **Avoid hot-row cache illusions.** Randomly sample real pools of IDs/cursors and mix reads + writes (e.g., 85% `GET`, 15% `POST`/`PATCH`) matching real production traffic telemetry.
3. **Always run with cold-ish + warm caches** separately so you know both steady-state capacity and worst-case failover recovery capacity.
4. **Stub/sandbox external paid dependencies** (Stripe, Twilio, SendGrid, SMS, OpenAI) or point strictly to mock servers — never burn real money or blast real users' emails during a load test.
5. **Match staging topology proportionally** (CPU/RAM ratios, PgBouncer, Redis, Nginx/ALB, TLS termination) — note scaling caveats explicitly in test reports.

---

## 4. Safety & Guardrails

- **Never run load tests against production** without explicit change-advisory approval, real-time on-call monitoring, instant kill-switch, and strictly rate-capped canary targets.
- **Keep metric tag cardinality low** (tag `endpoint: 'orders_list'`, never raw `/orders/<uuid>` paths).
- **Clean up synthetic records** post-test via dedicated tenant teardown so staging DBs don't bloat indefinitely.
- **Correlate k6 output directly with server observability:** CPU %, memory/RSS, Node event-loop lag / PHP-FPM active children, DB CPU/connections/locks/IOPS, Redis hit rate, and queue depth. Always record the **first resource to saturate** and the **exact max sustainable RPS** before breaching SLOs.
