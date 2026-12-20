# WebSockets, SSE & Real-Time Architecture Standard

> **Scope:** Server-Sent Events (SSE) vs WebSockets, horizontal scaling (Redis adapter), handshake authentication, tenant-scoped rooms, backpressure, and reconnection safety.  
> **Companion Specs:** [auth.md](./auth.md) · [multi-tenancy.md](./multi-tenancy.md) · [rate-limiting.md](./rate-limiting.md) · [notifications.md](./notifications.md)

---

## 1. Choose the Simplest Real-Time Transport

| Requirement | Recommended Transport | Why |
|---|---|---|
| Live dashboards, job progress, AI token streaming, notifications feed | **Server-Sent Events (SSE)** | Works over standard HTTP/2, auto-reconnects with `Last-Event-ID`, cookie/header auth, trivially proxied through CDNs/LBs. |
| Collaborative cursors, live chat, multiplayer editing, bi-directional low-latency control | **WebSockets (`ws` / Socket.IO)** | Full-duplex binary/text frames with minimal framing overhead. |
| Infrequent updates (every 30–60s) | **Conditional HTTP Polling (`ETag`)** | Zero persistent socket cost; simplest to scale and debug. |

---

## 2. Authentication & Tenant Isolation on Connections

1. **Authenticate during HTTP upgrade/handshake** — never accept an unauthenticated socket and wait for a client `"auth"` message!
   - Web browsers: `HttpOnly; Secure; SameSite=Lax` session cookie **plus strict `Origin` header validation** (browsers do not enforce CORS on WebSockets — CSWSH defense!).
   - Native/API clients: Short-lived single-use connection ticket (`POST /api/v1/realtime/ticket`, TTL 30s, Redis `GETDEL`) instead of putting long-lived JWTs in URL query strings (query strings leak in proxy logs!).
2. **Authorize every channel subscription.** Client requesting `subscribe: "tenant:{tid}:deal:{dealId}"` must be checked against `socket.auth.tenantId` AND entity permission. Never let a client pass arbitrary room names directly into `socket.join()`.
3. **Re-verify / evict revoked sessions.** Subscribe to a Redis control channel (`auth:revoked:{sessionId}` / `tenant:member_removed:{tenantId}:{userId}`) and forcibly disconnect revoked sockets immediately — don't leave a fired employee receiving live deal updates for hours!

---

## 3. Horizontal Scaling, Ordering & Reconnection Safety

WebSockets are **not durable storage**. Clients drop when walking through tunnels, switching Wi-Fi, or during pod rollouts.

- **Fan-out across pods:** Use Redis Pub/Sub (or Streams / NATS) adapter so an event published by Worker/API Pod A reaches a browser connected to Pod B.
- **Database is source of truth:** Persist events/state first (with monotonic `seq` / `updated_at`), commit, then broadcast minimal invalidation or delta (`{ type: "invoice.updated", id, version, seq }`).
- **Jittered reconnection + catch-up:** Clients reconnect with exponential backoff + random jitter (prevents thundering-herd reconnect storms after deploy!) and send `Last-Event-ID` / `lastSeq` to fetch missed updates via normal REST catch-up API.
- **Graceful deploy drain:** On `SIGTERM`, emit `reconnect` advisory (or close with code `1012 Service Restart`), stop accepting new upgrades, stagger disconnects slightly so clients reconnect smoothly across healthy pods.

---

## 4. Payload Hygiene, Heartbeats & Abuse Limits

- **Validate every inbound frame with Zod** and enforce strict `maxPayload` (e.g., `16–64 KB`).
- **Rate-limit inbound messages per socket** (e.g., max 20 msg/s burst) and cap concurrent sockets per user/tenant (e.g., max 10 tabs per user, max 500 per tenant).
- **Ping/Pong heartbeats** (every 25–30s; terminate half-open dead sockets missing 2 pongs) — keeps load balancers from silently dropping idle TCP connections and frees memory.
- **Backpressure protection:** Check `ws.bufferedAmount` (or drop non-critical cursor updates) so one slow mobile client cannot accumulate gigabytes of outbound send buffers and OOM the pod.
- **Set `X-Accel-Buffering: no`** and `Content-Type: text/event-stream` with periodic `: heartbeat\n\n` comments on SSE behind Nginx/ALB.

---

## 5. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Cross-Site WebSocket Hijacking (CSWSH) | Strict `Origin` allow-list check on HTTP Upgrade + `SameSite=Lax` cookie. |
| JWT leaked in reverse-proxy query logs | Use short-lived single-use ticket (`GETDEL`) or cookie auth on handshake. |
| Thundering herd after rolling restart | Client jittered backoff + staggered server close (`1012`). |
| Slow client OOMs WebSocket pod | Monitor `bufferedAmount`; disconnect stalled consumers exceeding threshold. |
| Revoked user still receives live events | Broadcast revocation over Redis Pub/Sub → immediate `socket.terminate()`. |
| Missed messages during tunnel drop | Persist in DB + client catch-up sync using monotonic `seq` / `Last-Event-ID`. |
