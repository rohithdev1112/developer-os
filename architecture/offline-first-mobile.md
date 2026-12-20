# Offline-First Mobile Architecture (React Native)

Blueprint for resilient field-service, CRM, delivery, and enterprise React Native (Expo & Bare CLI) applications that remain fast, trustworthy, and data-safe across flaky cellular, subway, and offline conditions.

---

## 1. Local-First Data Flow

```mermaid
flowchart TB
    ui["Screens & Components (Optimistic UI)"] --> query["Local Read Store (SQLite / WatermelonDB / MMKV)"]
    ui --> queue["Outbox Mutation Queue (Persistent SQLite)"]

    subgraph Sync["Sync Engine (Single Active Runner)"]
        net["Connectivity + AppState Listener"]
        push["Push Pending Mutations (FIFO + Idempotency Key)"]
        pull["Pull Delta Changes (Cursor / Checkpoint)"]
        conflict["Conflict Resolver (Version / Merge Policy)"]
    end

    sec["SecureStore / Keychain (Tokens & DB Encryption Key)"]
    api["Backend API (HTTPS + TLS 1.3)"]

    net --> push
    queue --> push
    push --> api
    api --> conflict
    conflict --> query
    pull --> api
    pull --> query
    sec -. "Auth Bearer / DEK" .-> push
    sec -. "Decrypt DB" .-> query
```

---

## 2. Storage Tier Selection

| Data Category | Storage Engine | Rules |
|---|---|---|
| Auth tokens, refresh tokens, DB encryption key (DEK) | `expo-secure-store` / `react-native-keychain` | Hardware-backed Keystore/Keychain only. **Never** `AsyncStorage`. |
| Relational domain cache & mutation queue | SQLite (`expo-sqlite` / SQLCipher / WatermelonDB / Drizzle) | Indexed by `(tenant_id, updated_at)`; encrypt if storing PII/financials |
| Small non-sensitive UI preferences (theme, onboarding flags) | MMKV (or encrypted MMKV) | Synchronous, fast; clear sensitive keys on logout |
| Server-state cache for online-only views | TanStack Query (+ persisted cache opt-in) | Explicitly segregate persisted keys per `(tenantId, userId)` |
| Binary attachments (photos, PDFs, signatures) | App document sandbox directory | Track upload status in SQLite queue; delete temp files after confirmed upload |

---

## 3. Mutation Outbox Queue Schema

```sql
CREATE TABLE pending_mutations (
    id              TEXT PRIMARY KEY,          -- UUIDv7 (used as Idempotency-Key header)
    tenant_id       TEXT NOT NULL,
    user_id         TEXT NOT NULL,
    entity_type     TEXT NOT NULL,
    entity_id       TEXT NOT NULL,
    operation       TEXT NOT NULL,             -- 'CREATE' | 'UPDATE' | 'DELETE'
    base_version    INTEGER,                   -- server version at edit time
    payload_json    TEXT NOT NULL,
    status          TEXT NOT NULL DEFAULT 'pending', -- pending | syncing | conflict | failed
    attempts        INTEGER NOT NULL DEFAULT 0,
    next_retry_at   INTEGER NOT NULL,
    last_error      TEXT,
    created_at      INTEGER NOT NULL
);
```

### Queue Execution Guarantees
- **Single-flight mutex:** Only one sync loop executes at a time (triggered on app foreground, network regain, manual pull-to-refresh, or background fetch).
- **Server-authoritative idempotency:** Every mutation sends `Idempotency-Key: <mutation.id>` so dropped responses during tunnels/flaky networks never duplicate records.
- **Partial ordering:** Group mutations by `entity_id` so an `UPDATE` never races ahead of its own `CREATE`.
- **Stop-on-auth-failure:** On `401`, perform single-flight token refresh. If refresh fails, pause sync queue, preserve unsynced local mutations (do **not** wipe silently!), and prompt re-authentication.

---

## 4. Delta Pull & Conflict Resolution

### Delta Pull Contract
`GET /api/v1/sync/pull?since=<opaque_cursor>&limit=200`
- Response returns `{ changes: [...], tombstones: [...], nextCursor, hasMore }`.
- Server uses monotonic server timestamp + tie-breaker ID (or logical revision sequence) so clock skew on mobile devices **never** causes missed updates.
- Apply each page and advance `nextCursor` inside **one SQLite transaction**.

### Conflict Resolution Matrix (Pick Explicitly per Entity)

| Entity Type | Strategy | Example |
|---|---|---|
| Telemetry / activity logs / notes | **Append-only merge** | Never conflict; deduplicate by client UUID |
| Non-critical profile fields | **Field-level Last-Write-Wins (server time)** | Display name, phone preference |
| Deal stage, task assignment, inventory qty | **Optimistic lock + explicit user merge UI** | Server returns `409 Conflict` with latest server state; prompt user to review/keep/overwrite |
| Financial amounts, approvals, posted invoices | **Server authoritative (never blind offline overwrite)** | Allow saving **draft** locally; submission validates online against server rules |

---

## 5. Multi-Account Security & Logout Wipe

1. Always scope local SQLite tables and cached files by `(tenant_id, user_id)`.
2. On explicit sign-out: warn user if unsynced `pending_mutations` exist (allow export/retry/discard), then revoke refresh token on server, clear Keychain/SecureStore tokens, wipe cached tenant data and attachments, and reset TanStack Query cache.
3. For regulated apps: detect jailbreak/root risk signals server-side (never rely solely on client checks), enforce biometric unlock (`LocalAuthentication`) after inactivity timeout, and disable OS screenshot preview for sensitive screens (`FLAG_SECURE` on Android / privacy blur overlay on iOS).

---

## 6. Related References

- [Offline Advanced Guide](../.ai/react-native/advanced/offline.md)
- [React Native Security](../.ai/react-native/security.md)
- [React Native Release Checklist](../checklists/react-native-release.md)
