# SLOs, Error Budgets & Alerting Hygiene

> **Scope:** Service Level Indicators/Objectives, error-budget governance, multi-window multi-burn-rate alerting math, and sustainable on-call practices.

---

## 1. SLI / SLO / SLA Definitions

- **SLI (Indicator):** Quantitative measure of user-experienced reliability (`good_events / total_valid_events × 100`).
- **SLO (Objective):** Internal target over a rolling window (usually 30 days) — drives engineering prioritization and alerting.
- **SLA (Agreement):** External contractual promise with financial/legal penalties — always **looser** than internal SLOs (e.g., SLO `99.95%`, SLA `99.9%`).

### Representative Production SLO Matrix

| Journey / Tier | SLI Definition | Rolling 30-Day SLO | Error Budget |
|---|---|---|---|
| **API Availability** | Valid non-5xx responses / total requests (excl. expected client 4xx & healthchecks) | `99.9%` | `43.2 min` / 30d |
| **API Latency** | Successful requests completed in `< 300ms` (p95) / `< 1000ms` (p99) | `99.0%` | `7.2 hr` equivalent |
| **Auth / Checkout** | Successful login/payment transactions / valid attempts | `99.95%` | `21.6 min` / 30d |
| **Queue Freshness** | Critical jobs started within `30s` of enqueue | `99.5%` | `3.6 hr` / 30d |

Avoid aiming for `100%`—chasing five nines when customers don't require it wastes enormous engineering velocity and prevents necessary deployments and chaos drills.

---

## 2. Error Budget Policy

Error budget = `1 - SLO` (e.g., for `99.9%` over 30 days, budget is `0.1%` failed requests).

Governance rules agreed **in advance** between Engineering and Product:
- **Budget remaining > 50%:** Ship normally; pursue planned features and experiments.
- **Budget remaining 20%–50%:** Heightened release caution; prioritize reliability regressions and flaky tests alongside roadmap.
- **Budget exhausted (≤ 0%):** Freeze non-critical feature launches (security fixes and reliability improvements only). Allocate sprint capacity to top root-cause contributors from recent incidents until budget recovers.

---

## 3. Multi-Window, Multi-Burn-Rate Alerting

Alerting on static single-point error thresholds (`error_rate > 1% for 5m`) generates massive noise during small blips and misses slow leaks. Alert on **error budget burn rate** using paired long + short windows (Google SRE standard, prevents stale alerts after recovery):

For a `99.9%` (30-day = 720h) SLO:

| Alert Tier | Severity | Long Window | Short Window | Burn Rate | Budget Consumed | Action |
|---|---|---|---|---|---|---|
| **Fast Burn** | **Page (SEV1/2)** | `1h` | `5m` | `14.4×` | `2%` in 1h | Immediate page (exhausts 30d budget in ~2 days) |
| **Moderate Burn** | **Page (SEV2)** | `6h` | `30m` | `6×` | `5%` in 6h | Immediate page (exhausts 30d budget in ~5 days) |
| **Slow Burn** | **Ticket (SEV3)** | `3d` | `6h` | `1×` | `10%` in 3d | Next-business-day ticket (no 3 AM wake-up!) |

Both windows must breach simultaneously to fire—when an outage mitigates, the short window clears rapidly so the alert resolves cleanly instead of staying stuck for hours.

```yaml
# Example Prometheus AlertingRule (API Fast Burn, 99.9% SLO -> error budget ratio 0.001)
groups:
  - name: slo_api_availability
    rules:
      - alert: ApiErrorBudgetFastBurn
        expr: |
          (
            sum(rate(http_requests_total{service="api",status=~"5.."}[1h]))
            /
            sum(rate(http_requests_total{service="api"}[1h]))
          ) > (14.4 * 0.001)
          and
          (
            sum(rate(http_requests_total{service="api",status=~"5.."}[5m]))
            /
            sum(rate(http_requests_total{service="api"}[5m]))
          ) > (14.4 * 0.001)
        labels:
          severity: page
          team: platform
        annotations:
          summary: "API burning 30d error budget at >14.4x (fast burn)"
          runbook_url: "https://runbooks.internal/api/high-5xx-burn"
          dashboard_url: "https://grafana.internal/d/api-slo"
```

---

## 4. Alert Design & On-Call Hygiene

1. **Symptom-based paging, cause-based dashboards:** Page on user impact (error burn, latency SLO, checkout drop, stale critical cron), **not** transient CPU spikes (`CPU > 80%`) unless unmitigated saturation guarantees imminent outage.
2. **Every page must be actionable and link a runbook:** Include `summary`, `impact`, `runbook_url`, `dashboard_url`, and exact service/env labels. If an alert fires and the responder takes no action, **delete or demote it** to a ticket/dashboard.
3. **Inhibition & grouping:** Suppress downstream symptom alerts when a root dependency alert fires (e.g., primary DB unreachable suppresses 20 per-endpoint 5xx alerts). Group alerts by `service` + `cluster` to avoid pager storms.
4. **Low-traffic floor protection:** Add a minimum request-rate guard (`sum(rate(...)) > 1`) so 1 failed test request at 3 AM doesn't calculate a 50% error rate.
5. **Health metrics review:** Review alert noise weekly in team standups. Target **< 2 actionable pages per engineer per on-call week** and zero unactionable alerts. Track MTTA, MTTR, and after-hours page count.
6. **Alert on missing telemetry:** Configure a dead-man's switch (`absent_over_time` / Watchdog heartbeat) so a crashed Prometheus/Alertmanager/OTel collector pages promptly instead of silently blinding the team.
