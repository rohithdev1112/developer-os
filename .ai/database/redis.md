# Redis 7+ Production Standards

> **Scope:** Caching architecture, data structures, memory/eviction policies, stampede protection, distributed locks, rate limiting, Streams, persistence, ACLs, and Cluster/Sentinel hygiene for Redis 7+.  
> **Rule:** Treat Redis as **volatile, ephemeral infrastructure** by default unless explicitly configured with `noeviction` + AOF `everysec` + replication for queue/stream durability. Never store the sole authoritative copy of financial or compliance records in Redis.

---

## 1. Data Structure Selection

| Use Case | Redis Structure | Complexity | Notes |
|---|---|---|---|
| Serialized DTO cache / idempotency flag | `STRING` (JSON/msgpack/protobuf) | O(1) | Set TTL always; keep values < 100 KB |
| Multi-field entity (session, user prefs) | `HASH` | O(1) per field | Memory-efficient (`listpack`); Redis 7.4+ supports per-field expiration (`HEXPIRE`) |
| Unique membership / tags / online users | `SET` | O(1) add/check | Cap cardinality; avoid `SMEMBERS` on huge sets (use `SSCAN`) |
| Leaderboards, sliding-window rate limit, delayed jobs | `SORTED SET` (`ZSET`) | O(log N) | Clean old entries with `ZREMRANGEBYSCORE` |
| Event queues / reliable fan-out | `STREAM` | O(1) append | Prefer over `Pub/Sub` whenever message loss is unacceptable |
| Ephemeral real-time broadcast (typing indicator) | `PUB/SUB` | O(N subs) | Fire-and-forget; zero persistence; drops if client disconnects |
| Approximate unique counts (DAU/UV) | `HYPERLOGLOG` | O(1), 12 KB fixed | ~0.81% standard error; massive RAM savings |
| Feature flags / daily retention bitmasks | `BITMAP` | O(1) | Compact per integer offset |

---

## 2. Memory, Eviction & TTL Discipline

### Choose `maxmemory-policy` per Dedicated Workload
**Never mix cache keys and queue/lock/session keys on the same Redis instance!**

| Workload | Policy | Why |
|---|---|---|
| Pure cache (regenerable from DB) | `allkeys-lfu` (preferred) or `allkeys-lru` | Evicts cold entries gracefully when RAM fills |
| Mixed cache (some keys have no TTL) | `volatile-lfu` / `volatile-lru` | Only evicts keys with explicit TTL |
| Queues, Streams, Distributed Locks, Rate Limits | **`noeviction`** | Returns write error instead of **silently deleting locks or jobs!** |

### TTL Jitter (Prevent Thundering Herd)
Never set identical fixed TTLs across bulk-populated cache keys—simultaneous expiration slams the primary DB:
```typescript
const BASE_TTL_SEC = 300;
const jitterSec = Math.floor(Math.random() * 60); // +0..60s (10-20%)
await redis.set(key, payload, { EX: BASE_TTL_SEC + jitterSec });
```

### Key Size & Command Safety
- **FORBIDDEN in production:** `KEYS *`, `FLUSHALL`, `FLUSHDB`, `MONITOR` (continuous), `SMEMBERS` / `HGETALL` / `LRANGE 0 -1` on unbounded collections (Redis is **single-threaded** for command execution—one O(N) command blocks every client!).
- Use cursor iteration: `SCAN`, `HSCAN`, `SSCAN`, `ZSCAN` with `COUNT 100-500`.
- Monitor big keys periodically during low traffic: `redis-cli --bigkeys` / `--memkeys` (or RDB offline analysis).
- Monitor hot keys: `redis-cli --hotkeys` (requires `maxmemory-policy` LFU).

---

## 3. Caching Patterns & Stampede Prevention

### Default: Cache-Aside (Lazy Loading) with Single-Flight Coalescing
1. Read from Redis.
2. On miss: coalesce concurrent in-process misses (single-flight map / mutex) **and** optionally acquire a short fill-lock (`SET lock:<key> 1 NX PX 2000`) so only 1 worker queries PostgreSQL while others wait briefly or serve stale-while-revalidate.
3. Cache **negative lookups** (`"__NULL__"` sentinel with short TTL 30–60s) to block cache-penetration attacks querying nonexistent IDs!
4. Cache invalidation: **invalidate (`DEL` / `UNLINK`) after DB commit**—never update cache *before* DB commit (rollback leaves poisoned cache). Use `UNLINK` instead of `DEL` for large values (async background free).

> **Multi-tenant safety:** Always embed `tenant_id` in cache keys (`prod:v1:{t:<tenant_id>}:...`). Never construct keys from unvalidated user input that allows colon-injection collisions.

---

## 4. Distributed Locking (Correct Usage & Limits)

### Safe Acquire + Atomic Lua Release
```typescript
// Acquire with unique random token (UUID / 16 random bytes)
const token = crypto.randomUUID();
const acquired = await redis.set(lockKey, token, { NX: true, PX: 10_000 });
if (acquired !== "OK") return null;

// Release ONLY if we still own the lock (atomic Lua check-and-delete!)
const RELEASE_LUA = `
  if redis.call("GET", KEYS[1]) == ARGV[1] then
    return redis.call("DEL", KEYS[1])
  else
    return 0
  end
`;
await redis.eval(RELEASE_LUA, { keys: [lockKey], arguments: [token] });
```

> **Critical Correctness Warning (GC Pauses & Failover):** Redis locks (including Redlock) are **efficiency/advisory locks**, NOT linearizable consensus locks! A GC pause exceeding TTL or an async replica failover can let two clients believe they hold the same lock simultaneously. For **financial/inventory/idempotency correctness**, always backstop with a **PostgreSQL unique constraint, version column, or monotonic fencing token**.

---

## 5. Atomic Sliding-Window / Token-Bucket Rate Limiter (Lua)

Executes atomically in one round-trip with zero race conditions:
```lua
-- KEYS[1] = rate limit key, ARGV[1] = now_ms, ARGV[2] = window_ms, ARGV[3] = limit, ARGV[4] = unique_member
local key = KEYS[1]
local now = tonumber(ARGV[1])
local window = tonumber(ARGV[2])
local limit = tonumber(ARGV[3])
local member = ARGV[4]

redis.call('ZREMRANGEBYSCORE', key, '-inf', now - window)
local count = redis.call('ZCARD', key)
if count >= limit then
  local oldest = redis.call('ZRANGE', key, 0, 0, 'WITHSCORES')
  local retry_after = oldest[2] and (tonumber(oldest[2]) + window - now) or window
  return {0, 0, math.ceil(retry_after)}
end

redis.call('ZADD', key, now, member)
redis.call('PEXPIRE', key, window)
return {1, limit - count - 1, 0}
```

---

## 6. Reliable Work Queues with Redis Streams

```text
# Producer (cap stream memory with approximate MAXLEN ~)
XADD prod:v1:stream:webhooks MAXLEN ~ 100000 * tenant_id "..." event_id "..."

# Setup consumer group once
XGROUP CREATE prod:v1:stream:webhooks workers $ MKSTREAM

# Worker consume (blocks up to 2s)
XREADGROUP GROUP workers worker-1 COUNT 10 BLOCK 2000 STREAMS prod:v1:stream:webhooks >

# Acknowledge after durable processing
XACK prod:v1:stream:webhooks workers <message-id>

# Reclaim crashed workers' idle messages (> 60s)
XAUTOCLAIM prod:v1:stream:webhooks workers worker-2 60000 0-0 COUNT 20
```

---

## 7. Persistence, HA & Clustering

| Mode | Durability | Use Case |
|---|---|---|
| Disabled (`save ""`, `appendonly no`) | None (fastest) | Pure volatile cache |
| RDB snapshots only | Minutes of loss | Warm cache restart |
| **AOF `appendfsync everysec` + `aof-use-rdb-preamble yes`** | <= 1s loss (best balance) | Sessions, streams, rate limits |
| AOF `appendfsync always` | ~0 loss (heavy latency) | Avoid—use PostgreSQL instead |

- **Redis Sentinel:** High availability (automatic primary failover) for datasets fitting on 1 node (typical sweet spot: <= 25–50 GB). Requires odd number of sentinels (>= 3).
- **Redis Cluster:** Horizontal sharding across 16,384 hash slots when RAM or single-core throughput exceeds 1 node.
  - Multi-key commands (`MGET`, Lua scripts, `MULTI/EXEC`) **fail with `CROSSSLOT`** unless all keys share a hash tag `{...}` (e.g., `{t:tenant1}:a` and `{t:tenant1}:b`).
  - Beware **hot-slot skew** if one giant tenant shares a single hash tag!

---

## 8. Security Hardening (`redis.conf` + ACLs)

```conf
# Network & Transport
bind 10.0.0.0/8 127.0.0.1      # NEVER bind 0.0.0.0 on public interface
protected-mode yes
port 0                         # Disable plaintext port when TLS is enforced
tls-port 6379
tls-auth-clients yes           # mTLS when feasible

# Disable dangerous commands via ACLs (Redis 6+ preferred over rename-command)
user default off
user app_api on >STRONG_SECRET_FROM_VAULT ~prod:v1:* +@read +@write +@fast +@hash +@set +@sortedset +@stream +eval +evalsha -@dangerous -keys -flushall -flushdb -config -debug -shutdown -script -module
user ops_readonly on >OPS_SECRET ~* +info +ping +slowlog +client +memory|stats -@write -@dangerous
```
- Never embed passwords in repo configs or unencrypted URLs (`rediss://` for TLS).
- Set `tcp-keepalive 60`, client timeouts (`timeout 300`), and `maxclients` aligned to app pool sizes.
