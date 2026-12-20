# React Native Advanced: Offline-First Architecture & Sync Queues

> **Purpose:** Production offline-first data architecture covering local SQLite/WatermelonDB storage, persistent idempotent outbox mutation queues, conflict resolution strategies, exponential backoff, delta sync cursors, and multi-tenant wipe rules.  
> **Companions:** [../state-management.md](../state-management.md), [../api.md](../api.md), [../security.md](../security.md).

---

## 1. Choose the Right Offline Tier

Do not over-engineer CRDT sync engines for apps that only need cached reads.

| Tier | Capability | Recommended Stack |
|---|---|---|
| **Tier 1: Offline-Tolerant Read Cache** | Show last-fetched screens, offline banner, graceful retry | TanStack Query + MMKV persister (`gcTime: 24h`) |
| **Tier 2: Offline Writes (Outbox Queue)** | Queue discrete user actions (form submits, photo uploads, inspections) while offline; flush on reconnect | SQLite (`expo-sqlite` / `op-sqlite`) outbox table + idempotent APIs |
| **Tier 3: Full Local-First Sync** | Sub-10ms local queries over 10k+ records, bidirectional delta sync, multi-device conflict resolution | WatermelonDB / PowerSync / ElectricSQL + SQLite (SQLCipher if PII) |

---

## 2. Transactional Outbox Pattern (SQLite Queue)

Never store offline mutation queues solely in Redux/Zustand memory — an OS memory kill drops user work permanently. Persist every mutation inside SQLite **atomically** alongside any local optimistic record update:

```sql
CREATE TABLE IF NOT EXISTS sync_outbox (
  id                TEXT PRIMARY KEY,          -- UUID v7 generated client-side (also used as Idempotency-Key)
  tenant_id         TEXT NOT NULL,
  user_id           TEXT NOT NULL,
  entity_type       TEXT NOT NULL,             -- e.g., 'inspection', 'expense'
  entity_id         TEXT NOT NULL,
  operation         TEXT NOT NULL,             -- 'CREATE' | 'UPDATE' | 'DELETE'
  payload_json      TEXT NOT NULL,
  local_file_paths  TEXT,                      -- JSON array of private-dir attachments
  attempts          INTEGER NOT NULL DEFAULT 0,
  status            TEXT NOT NULL DEFAULT 'pending', -- 'pending' | 'in_flight' | 'failed_permanent' | 'synced'
  last_error        TEXT,
  next_retry_at     INTEGER NOT NULL,          -- Unix epoch ms
  created_at        INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_outbox_status_retry
  ON sync_outbox (tenant_id, user_id, status, next_retry_at);
```

### Worker Guarantees
- **Single active drain mutex** — never run two overlapping flush loops across simultaneous `NetInfo` + `AppState` events.
- **Strictly FIFO per `entity_id`** — never send an `UPDATE` before its preceding `CREATE` succeeds; independent entities may flush with bounded concurrency (e.g., 2–3 in flight).
- **Idempotency mandatory:** Backend accepts `Idempotency-Key: <outbox.id>` and guarantees exactly-once side effects on timeout/retry duplicates.
- **Attachment staging:** Upload local files to pre-signed URL **first**; persist returned remote `assetKey` before submitting the JSON mutation so retried JSON posts don't re-upload 10 MB photos.
- **Terminal error handling:** `400`/`422`/`403`/`409` → mark `failed_permanent`, halt retries on that item (do **not** head-of-line block unrelated entities!), and surface a visible "Needs Review" sync center UI so zero user data disappears silently.
- **Backoff schedule:** `1s → 2s → 4s → 8s → 30s → 2m → 10m` with jitter; reset retry counter on explicit manual "Retry now" tap.

---

## 3. Conflict Resolution Strategies

Explicitly pick **per entity** (never default blindly to silent Last-Write-Wins for money or inventory):

| Entity Example | Strategy |
|---|---|
| User profile prefs, display settings | **Last-Write-Wins (LWW)** using server-assigned `updatedAt` (never trust skewed device clocks!) |
| Checklists, tags, field notes | **Field-level merge** (merge changed keys only using base snapshot) |
| Inventory counts, financial transactions, wallet balances | **Immutable append-only events / server-authoritative ledger** (no blind overwrites) |
| Contracts, work orders, approvals | **Optimistic Concurrency Control (`version` / `ETag` `If-Match`)** → `409 Conflict` prompts manual diff/resolution |

---

## 4. Delta Pull Sync Rules

- Query `GET /api/v1/sync/<entity>?cursor=<opaqueServerCursor>&limit=200`.
- **Never paginate delta sync by client device timestamp** — clock drift and in-flight DB transactions cause silently missed rows. Use server-issued monotonic cursors / sequence numbers.
- **Soft deletes (tombstones):** Server returns deleted IDs (`deletedAt != null`) so offline clients remove records cleanly; compact tombstones older than max supported offline window (e.g., 90 days) and trigger full resync when client cursor expires (`410 Gone`).

---

## 5. UX, Security & Logout Hygiene

- Distinguish **Offline Banner** ("You're offline — changes saved on device"), **Pending Sync Badge** ("3 items waiting to upload"), and **Failed Sync Action** ("1 item needs attention").
- Encrypt local SQLite DB via **SQLCipher** (key in Keychain/SecureStore) whenever caching customer PII, invoices, or medical/field records.
- **Logout with pending outbox:** Warn the user explicitly ("You have 3 unsynced inspections. Signing out will discard them unless synced first.") — offer "Sync now", "Cancel", or explicit "Discard & Sign Out". Never leak User A's unsynced outbox into User B's session.
