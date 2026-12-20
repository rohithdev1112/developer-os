# Runbook: [Service / Alert Name]

- **Alert Name:** `[Exact alert rule title]`
- **Severity:** `[SEV-1 Page | SEV-2 Page | SEV-3 Ticket]`
- **Service / Tier:** `[Service Name — Tier 0 / 1 / 2]`
- **Owner Team / Escalation Channel:** `[Team / #ops-channel]`
- **SLO Impacted:** `[e.g., API Availability 99.95% / Invoice Settlement < 5 min]`
- **Last Verified Drill:** `[YYYY-MM-DD]`

---

## 1. Symptoms & User Impact

What triggered this alert, and what are customers experiencing right now? (e.g., `5xx` spike > 2% for 5 min on `/api/v1/payments`, webhook processing stalled, ledger variance > 0).

## 2. Immediate Triage (First 5 Minutes)

1. **Check blast radius:** Open `[Dashboard URL]` — is it all tenants or a single tenant/region/endpoint?
2. **Check recent changes:** Inspect latest deployments, DB migrations, config changes, or feature-flag flips in the last 2 hours.
3. **Check external status pages:** `[PSP / IdP / Cloud Provider status URLs]`.
4. **Declare incident if SEV-1/SEV-2:** Open incident channel, assign Incident Commander + Comms Lead, post initial status update.

## 3. Diagnostic Checks

> Use **read-only** queries and approved observability tools only. Never paste secrets or raw PII into incident channels.

```text
# Logs query (replace trace/time window)
[Exact log filter query]

# Key metrics to verify
- Error rate by route & status code
- DB connection pool saturation & active locks
- Queue oldest message age & DLQ depth
- Downstream timeout / circuit breaker state
```

```sql
-- Read-only lock/long-running query check (PostgreSQL)
SELECT pid, now() - query_start AS duration, state, wait_event_type, wait_event, left(query, 120) AS query
FROM pg_stat_activity
WHERE state <> 'idle'
ORDER BY duration DESC
LIMIT 20;
```

## 4. Mitigation Actions (Stop the Bleeding First)

| Likely Cause | Immediate Mitigation | Verification |
|---|---|---|
| Bad deploy / code regression | `[Roll back container digest to previous tag]` | Error rate drops within 5 min |
| Risky feature launch | `[Disable feature flag <flag_name>]` | Affected flow stabilizes |
| Runaway tenant / abuse spike | `[Apply per-tenant rate limit / WAF block]` | Global latency returns to baseline |
| Queue poison pill / DLQ backup | `[Pause faulty consumer, fix/isolate, replay throttled]` | Queue age trends downward |
| DB lock / saturation | `[Kill blocking runaway query after confirming safety; scale pool]` | Active locks clear |

## 5. Forbidden Actions During Incident

- Do **not** run unreviewed `DELETE`/`UPDATE` SQL against production financial/ledger tables.
- Do **not** disable RLS, authentication, webhook HMAC verification, or audit logging to "unblock" traffic.
- Do **not** wipe DLQs before exporting metadata for root-cause analysis.

## 6. Recovery Verification & Follow-Up

- [ ] Primary alert cleared and stayed green for >= 15 consecutive minutes.
- [ ] DLQ / outbox backlog drained or explicitly tracked with owner.
- [ ] Financial / inventory reconciliation executed if money or stock paths were impacted.
- [ ] Customer status page updated to Resolved.
- [ ] Schedule blameless [Postmortem](./postmortem.md) within 48 hours for SEV-1/SEV-2.

## 7. Escalation Contacts

| Role | Primary | Backup | Escalate After |
|---|---|---|---|
| On-Call Engineer | `[PagerDuty schedule]` | `[Backup]` | Immediate |
| DBA / Platform Lead | `[Schedule]` | `[Lead]` | 15 min unresolved |
| Security Incident Lead | `[Security page]` | `[CISO/Owner]` | Any suspected breach/data leak |
