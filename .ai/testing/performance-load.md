# Performance & Load Testing (k6)

> **Purpose:** Empirically validate throughput, tail latency (p95/p99), error rate, DB connection-pool saturation, memory stability, and noisy-neighbor fairness against explicit SLOs before production release.

---

## 1. Test Profiles & Targets

| Profile | Purpose | Shape | Trigger |
|---|---|---|---|
| **Smoke** | Verify script & critical routes under minimal concurrency | 1–5 VUs, 1 min | Every merge to `main` (staging) |
| **Load** | Confirm SLOs at expected normal + peak production traffic | Ramp to peak RPS, hold 10–15 min | Pre-release / major perf change |
| **Stress** | Find saturation ceiling & failure mode (queue backlog, pool timeout, 429) | Step ramp beyond 2x–3x peak | Quarterly / infra resize |
| **Spike** | Verify autoscaling, rate limiting, and recovery after sudden burst | Instant jump 1x → 5x → 1x | Before launches / campaigns |
| **Soak (Endurance)** | Detect memory leaks, unclosed DB/socket handles, cache growth | 50–70% peak for 2–4 hours | Nightly/weekly release candidate |

> **Safety Rule:** Run load tests strictly against an **isolated staging environment** matching production sizing/ratios — never against live customer production traffic or unapproved third-party APIs (use WireMock/stub gateway).

---

## 2. Production-Grade k6 Script Pattern

```js
import http from 'k6/http';
import { check, sleep } from 'k6';

export const options = {
  stages: [
    { duration: '2m', target: 50 },
    { duration: '10m', target: 50 },
    { duration: '2m', target: 0 },
  ],
  thresholds: {
    http_req_failed: ['rate<0.005'],          // < 0.5% error rate
    http_req_duration: ['p(95)<250', 'p(99)<600'], // SLO latency budget (ms)
    'http_req_duration{endpoint:invoices_list}': ['p(95)<200'],
  },
};

const BASE_URL = __ENV.TARGET_URL;
const TOKEN = __ENV.TEST_AUTH_TOKEN;

export default function () {
  const res = http.get(`${BASE_URL}/api/v1/invoices?limit=25`, {
    headers: { Authorization: `Bearer ${TOKEN}` },
    tags: { endpoint: 'invoices_list' },
  });

  check(res, {
    'status is 200': (r) => r.status === 200,
    'has items array': (r) => Array.isArray(r.json('items')),
  });

  sleep(0.5);
}
```

---

## 3. Realistic Workload Design Rules

- **Multi-Tenant Distribution:** Use realistic tenant skew (e.g., 1 heavy tenant + 50 typical tenants) to catch noisy-neighbor starvation, hot Redis keys, and missing composite indexes.
- **Realistic Data Cardinality:** Seed target tables with production-scale row counts (e.g., 1M+ rows for hot ledger/audit tables) — load testing against 100 rows proves nothing.
- **Read/Write Mix:** Match actual production ratios (e.g., 85% reads, 15% mutations with unique `Idempotency-Key` headers).
- **Zero Hardcoded Secrets:** Inject `TARGET_URL` and short-lived test tokens via env vars (`__ENV`).

---

## 4. Telemetry Capture & Exit Gate

During every load/stress run, correlate k6 output with server-side telemetry:
- API RED metrics (RPS, 4xx/5xx ratio, p50/p95/p99 latency).
- DB CPU, active/waiting pool connections, slow query log, lock waits, buffer hit ratio, replication lag.
- Node.js event-loop lag / heap usage / GC pauses or PHP-FPM active workers / queue backlog.
- Redis hit rate, memory fragmentation, eviction count.

**Pass Criteria:** All k6 thresholds green, zero unbounded memory growth, zero DB connection exhaustion, graceful recovery within 60s after spike ends.
