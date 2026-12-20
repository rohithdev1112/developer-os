# MongoDB 7+ Production Standards

> **Scope:** Document schema modeling, `$jsonSchema` validation, ESR indexing, transactions, aggregation optimization, sharding, change streams, and operator-injection security for MongoDB 7.x+.  
> **Use Case Fit:** Catalogs, CMS, flexible multi-variant attributes, event ingestion, read-optimized aggregates. **Do NOT use MongoDB as the primary double-entry billing/accounting ledger** unless strict relational constraints are impossible—use PostgreSQL for financial/ERP/multi-entity invariants.

---

## 1. Document Modeling Patterns

**Core Rule:** *Data that is queried and updated together is stored together* — subject to the **16 MB hard BSON document limit** and working-set RAM efficiency.

| Relationship | Cardinality | Pattern |
|---|---|---|
| One-to-Few | 1–50 bounded items (addresses, tags) | **Embed** inside parent document |
| One-to-Many | 50–1,000+ growing items (comments, order events) | **Reference** child collection (`parentId`) |
| One-to-Squillions | Unbounded logs / telemetry / audit events | **Reference** from child to parent (never array in parent!) |
| Hot subset + long tail | Product with 10,000 reviews, UI shows top 5 | **Subset Pattern:** embed top 5 recent reviews; store full set in `reviews` collection |
| High-frequency time-series | IoT / metrics | **Native Time-Series Collection** (or Bucket Pattern) |
| Computed rollups | Dashboard totals, comment counts | **Computed Pattern:** update counter atomically with `$inc` |

### Anti-Patterns to Reject
- **Unbounded arrays** (`user.notifications.push(...)`, `invoice.auditLogs.push(...)`) — causes document relocation, WiredTiger write amplification, massive index churn, and eventually hits the 16 MB limit.
- **Normalized SQL-style 8-collection `$lookup` joins** — defeats the purpose of MongoDB and destroys throughput.
- **Dynamic user data as field keys** (`{ "attributes": { "acme-sku-123": 5 } }`) — prevents normal indexing; use `attributes: [{ key: "acme-sku-123", value: 5 }]` with compound index `{ "attributes.key": 1, "attributes.value": 1 }`.
- **Using floating-point `Number` for money** — always store **integer minor units** (`Int64` / `Long`) or **`Decimal128`**.

---

## 2. Server-Side `$jsonSchema` Validation

Never treat MongoDB as "schemaless." Enforce strict schemas with `schemaVersion` directly on every production collection:

```javascript
db.createCollection("invoices", {
  validator: {
    $jsonSchema: {
      bsonType: "object",
      required: ["_id", "tenantId", "customerId", "schemaVersion", "status", "currencyCode", "totalMinor", "createdAt"],
      additionalProperties: false,
      properties: {
        _id: { bsonType: "objectId" },
        tenantId: { bsonType: "string", minLength: 1 },
        customerId: { bsonType: "string", minLength: 1 },
        schemaVersion: { bsonType: "int", minimum: 1 },
        status: { enum: ["draft", "issued", "paid", "void"] },
        currencyCode: { bsonType: "string", pattern: "^[A-Z]{3}$" },
        totalMinor: { bsonType: "long", minimum: 0 },
        lineItems: {
          bsonType: "array",
          maxItems: 500,
          items: {
            bsonType: "object",
            required: ["sku", "quantity", "unitPriceMinor"],
            additionalProperties: false,
            properties: {
              sku: { bsonType: "string", minLength: 1, maxLength: 64 },
              quantity: { bsonType: "int", minimum: 1 },
              unitPriceMinor: { bsonType: "long", minimum: 0 }
            }
          }
        },
        createdAt: { bsonType: "date" },
        updatedAt: { bsonType: "date" },
        deletedAt: { bsonType: ["date", "null"] }
      }
    }
  },
  validationLevel: "strict",
  validationAction: "error"
});
```
> **Migration note:** When evolving schema versions, switch `additionalProperties: true` temporarily or accept `schemaVersion: { enum: [1, 2] }` during rolling deploys (expand-contract), then tighten back to `strict`.

---

## 3. Indexing & Query Rules

1. **Always follow ESR:** **E**quality -> **S**ort -> **R**ange.
   ```javascript
   // Query: { tenantId: X, status: "issued", dueDate: { $lt: Y } } .sort({ dueDate: 1 })
   db.invoices.createIndex(
     { tenantId: 1, status: 1, dueDate: 1 },
     { name: "idx_tenant_status_due" }
   );
   ```
2. **Always include `tenantId` as leading key** on multi-tenant collections.
3. **Never index parallel arrays** in a single compound index (MongoDB rejects it).
4. **Partial indexes** reduce RAM footprint dramatically for sparse predicates (`{ deletedAt: null }`).
5. **TTL indexes** for ephemeral tokens/idempotency/sessions (`expireAfterSeconds: 0` on a `Date` field `expiresAt`). Note: TTL cleanup runs ~every 60s and is NOT instant—always check `expiresAt > now` in query filters!
6. **Wildcard indexes** (`{ "metadata.$**": 1 }`) only when keys are genuinely tenant-defined; exclude unused fields via `wildcardProjection`.
7. **Always use explicit projections** to avoid transferring huge nested documents over the wire.
8. **Paginate with keyset cursors** (`{ _id: { $lt: lastId } }` or `{ createdAt: ..., _id: ... }`), never deep `.skip(50000)`.

---

## 4. Write Concern, Read Concern & Multi-Document Transactions

### Production Defaults (Replica Set)
- **Write Concern:** `{ w: "majority", j: true, wtimeout: 5000 }` — prevents acknowledging writes lost during primary failover.
- **Read Concern:** `"majority"` (or `"linearizable"` / `"snapshot"` for transactions requiring strict consistency).
- **Read Preference:** `"primary"` for read-after-write consistency; `"secondaryPreferred"` only for staleness-tolerant analytics/reporting.
- **Retryable Writes & Reads:** Always enabled in driver connection URI (`retryWrites=true&retryReads=true`).

### Multi-Document ACID Transactions
Keep transactions **rare, small, and fast** (MongoDB default transaction lifetime limit is **60 seconds**, and large transactions pressure WiredTiger cache and oplog):
```javascript
const session = client.startSession();
try {
  await session.withTransaction(
    async () => {
      const updated = await db.collection("wallets").findOneAndUpdate(
        { tenantId, _id: walletId, balanceMinor: { $gte: amountMinor } },
        { $inc: { balanceMinor: -amountMinor }, $set: { updatedAt: new Date() } },
        { session, returnDocument: "after" }
      );
      if (!updated) throw new Error("INSUFFICIENT_FUNDS");

      await db.collection("wallet_events").insertOne(
        { tenantId, walletId, deltaMinor: -amountMinor, createdAt: new Date() },
        { session }
      );
    },
    {
      readConcern: { level: "snapshot" },
      writeConcern: { w: "majority" },
      readPreference: "primary"
    }
  );
} finally {
  await session.endSession();
}
```
> `session.withTransaction()` automatically retries `TransientTransactionError` and `UnknownTransactionCommitResult`—ensure your callback has **no side effects outside MongoDB** (no emails, no Stripe API calls inside the callback!).

---

## 5. Sharding Rules (When Single Replica Set Is Insufficient)

Only shard when storage > 2–4 TB or write IOPS/RAM exceed the largest vertical node.
- **Good shard key:** High cardinality, high write distribution, aligns with query routing (targeted queries vs scatter-gather).
  - Multi-tenant default: **Compound `{ tenantId: 1, _id: 1 }`** (targeted per-tenant queries, prevents single-hot-tenant chunk jumboization).
  - Or `{ tenantId: "hashed" }` for even write spread if range scans across tenants aren't needed.
- **Bad shard keys:** Low cardinality (`status`, `countryCode`), monotonic values (`createdAt`, `ObjectId` alone — sends 100% of writes to 1 shard!).
- Note: MongoDB 5.0+ supports `reshardCollection`, which is still heavy—design shard keys carefully upfront.

---

## 6. Change Streams (Reactive Outbox / CDC)

- Persist `resumeToken` (`change._id`) atomically after processing each event.
- Size the **oplog** generously (e.g., 24–72 hours of peak writes) so a stalled consumer can resume without missing history (`ChangeStreamHistoryLost`).
- Use `fullDocument: "updateLookup"` sparingly (issues extra read per event) or `fullDocument: "whenAvailable"` with `changeStreamPreAndPostImages` enabled (MongoDB 6.0+) for race-free snapshots.

---

## 7. Security Hardening (Zero NoSQL Injection)

1. **Operator Injection Defense (CRITICAL):**
   - Never pass raw `req.body`, `req.query`, or parsed JSON directly into `.find()`, `.updateOne()`, or `.aggregate()`.
   - Validate **every** input with Zod/Valibot enforcing strict primitive types (`z.string()`, `z.number()`). Reject objects containing keys starting with `$` or containing `.`.
   - Set server parameter `javascriptEnabled: false` to disable `$where`, `$function`, `$accumulator`, and `mapReduce`.
2. **Authentication & Transport:**
   - Enforce SCRAM-SHA-256 (or X.509 / OIDC) with least-privilege database roles (`readWrite` scoped to single DB—never `root` or `dbAdminAnyDatabase`).
   - Enforce TLS 1.2+/1.3 (`tls.mode: requireTLS`).
   - Bind only to private VPC/subnet IPs; never expose port `27017` to the public internet.
3. **Encryption at Rest & CSFLE:**
   - Enable WiredTiger encryption at rest with KMS key rotation.
   - For high-sensitivity PII (SSN, bank account numbers, tax IDs), use **Queryable Encryption** or **Client-Side Field Level Encryption (CSFLE)** so compromised DB snapshots cannot reveal plaintext values.
4. **Connection Pooling & Timeouts:**
   - Always pass `maxTimeMS` on user-facing queries/aggregations (e.g., `maxTimeMS(5000)`) so runaway scans don't starve WiredTiger tickets.
   - Reuse a single `MongoClient` instance per process; never open a client per request.
