# Stack Blueprint: MongoDB 7+

> **Purpose:** Production schema modeling, security hardening, indexing, transaction rules, and operational guidance for MongoDB.  
> **Rules:** [../rules/security.md](../rules/security.md), [../rules/database.md](../rules/database.md).

---

## 1. When to Use (and NOT Use) MongoDB

| Good Fit | Poor Fit (Use PostgreSQL Instead) |
|---|---|
| Flexible product catalogs, CMS content, variant attributes | Double-entry accounting ledgers, complex financial reconciliation |
| Event/activity timelines, audit payloads, config documents | Deep multi-table relational joins with strict ad-hoc BI reporting |
| High-write denormalized read projections / caches | Multi-tenant systems requiring database-enforced RLS policies |

---

## 2. Schema Validation & Indexing (`MUST`)

Always enforce server-side `$jsonSchema` validation and explicit compound indexes leading with `tenant_id`:

```js
db.createCollection("products", {
  validator: {
    $jsonSchema: {
      bsonType: "object",
      required: ["tenant_id", "sku", "name", "price_minor", "currency", "created_at"],
      additionalProperties: false,
      properties: {
        _id: { bsonType: "objectId" },
        tenant_id: { bsonType: "string", minLength: 1 },
        sku: { bsonType: "string", minLength: 1, maxLength: 64 },
        name: { bsonType: "string", minLength: 1, maxLength: 200 },
        price_minor: { bsonType: "long", minimum: 0 }, // NEVER double!
        currency: { bsonType: "string", pattern: "^[A-Z]{3}$" },
        attributes: { bsonType: "object" },
        created_at: { bsonType: "date" },
        updated_at: { bsonType: "date" }
      }
    }
  }
});

db.products.createIndex({ tenant_id: 1, sku: 1 }, { unique: true, name: "uq_products_tenant_sku" });
db.products.createIndex({ tenant_id: 1, created_at: -1, _id: -1 }, { name: "idx_products_tenant_created" });
```

> **Note:** Use `Int64`/`Long` or `Decimal128` for money — never IEEE-754 `double`. Avoid unbounded growing arrays inside a single document (`16MB` doc limit + index rewrite amplification); bucket or split into child collections instead.

---

## 3. NoSQL Injection Defense (`MUST`)

```ts
import { z } from "zod";

const ProductLookupSchema = z.object({
  sku: z.string().trim().min(1).max(64),
}).strict();

// GOOD: explicit validated scalar bound to typed filter + explicit projection
const parsed = ProductLookupSchema.parse(req.query);
const product = await products.findOne(
  { tenant_id: req.auth.tenantId, sku: parsed.sku },
  { projection: { _id: 1, sku: 1, name: 1, price_minor: 1, currency: 1 } },
);
```

- **Banned:** `products.find(req.query)` or `products.findOne({ email: req.body.email })` without Zod string validation (attacker sends `{ "email": { "$ne": null } }`).
- **Banned:** `$where` (executes arbitrary server-side JS), raw user strings inside `$regex` (ReDoS — escape metacharacters or use Atlas Search / text index).

---

## 4. Transactions & Ops Checklist
- **Replica set required** for multi-document ACID transactions (`session.withTransaction(...)`). Keep transactions short (`< 60s`).
- **Disable Mongoose `autoIndex` in production**; run explicit index migration scripts.
- **ESR index rule:** Equality → Sort → Range field order in compound indexes.
- **Keyset pagination:** Sort/filter by `(created_at, _id)` — avoid deep `.skip(50000)`.
- **Security:** Auth enabled, TLS required, IP allowlist/private VPC, least-privilege app DB user, point-in-time backups tested via restore drill.
