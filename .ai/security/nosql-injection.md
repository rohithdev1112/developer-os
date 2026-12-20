# NoSQL Injection Prevention Specification

> **Standards:** OWASP ASVS v4.0.3 V5.3 (Level 2), CWE-943.  
> **Scope:** MongoDB (official driver & Mongoose), Redis, Elasticsearch/OpenSearch, and JSON-query document stores.

---

## 1. Threat Vectors

- **MongoDB operator injection:** JSON body `{"email": {"$ne": null}, "password": {"$gt": ""}}` or query string `?user[$ne]=admin` turns an equality lookup into a wildcard bypass.
- **JavaScript execution operators:** `$where`, `$function`, `$accumulator`, and `mapReduce` execute server-side JS (enables injection + DoS).
- **`$regex` ReDoS:** Attacker supplies catastrophic backtracking regex (`^(a+)+$`) to peg MongoDB CPU at 100%.
- **Aggregation pipeline injection:** Passing user JSON stages (`$lookup`, `$out`, `$merge`, `$expr`) directly into `collection.aggregate()`.
- **Prototype pollution / key injection:** Keys starting with `$` or containing `.` (`{"$set": ...}`, `{"role.admin": true}`) mutate unexpected document fields.
- **Redis command / CRLF injection:** Interpolating unvalidated strings into Lua `EVAL` or raw protocol builders.

---

## 2. Hard Rules

1. **Enforce primitive scalar types strictly** via Zod (`z.string()`, `z.number()`, `z.boolean()`) before passing any value to a MongoDB filter or Redis command. Never pass `req.body` or `req.query` objects directly.
2. **Disable `$where` and server-side JS execution** in `mongod.conf`:
   ```yaml
   security:
     javascriptEnabled: false
   ```
3. **Use `$eq` explicitly** when querying untrusted scalars if schema guarantees are weaker, or sanitize recursively to reject any key starting with `$` or containing `.` / `\0`.
4. **Never pass user-supplied regex directly to `$regex`:** Escape regex metacharacters or use exact/Atlas Search text indexes.
5. **Enable Mongoose `sanitizeFilter` and `strictQuery`:** `mongoose.set('strictQuery', true); mongoose.set('sanitizeFilter', true);` — and still validate via Zod first.
6. **Always enforce `tenantId`** as an immutable server-assigned top-level filter (`{ ...validatedFilter, tenantId: auth.tenantId }`). Put `tenantId` **last** (after spread) so it can never be overwritten!

---

## 3. Vulnerable vs Hardened Patterns (TypeScript / MongoDB)

```ts
// VULNERABLE: Trusts req.body shape directly — allows {"$ne": null} auth bypass & tenant override
app.post('/api/v1/login', async (req, res) => {
  const user = await usersCol.findOne({
    email: req.body.email,
    password: req.body.password,
  });
  // Attacker sends {"email": {"$ne": ""}, "password": {"$ne": ""}} -> logs in as first user!
});

// HARDENED: Strict Zod schema enforces string scalars + rejects extra keys + explicit tenant scope
import { z } from 'zod';
import { ObjectId } from 'mongodb';

const searchContactsSchema = z
  .object({
    email: z.string().trim().email().max(254).optional(),
    status: z.enum(['lead', 'active', 'archived']).optional(),
    tag: z.string().trim().min(1).max(40).regex(/^[a-z0-9-]+$/i).optional(),
    cursor: z.string().refine((v) => ObjectId.isValid(v), 'Invalid cursor ID').optional(),
    limit: z.coerce.number().int().min(1).max(100).default(25),
  })
  .strict();

export async function searchContacts(tenantId: string, rawQuery: unknown) {
  const parsed = searchContactsSchema.parse(rawQuery);

  // Build explicit typed filter — never spread raw user objects
  const filter: Record<string, unknown> = {};
  if (parsed.email !== undefined) filter.email = { $eq: parsed.email.toLowerCase() };
  if (parsed.status !== undefined) filter.status = { $eq: parsed.status };
  if (parsed.tag !== undefined) filter.tags = { $eq: parsed.tag };
  if (parsed.cursor !== undefined) filter._id = { $lt: new ObjectId(parsed.cursor) };

  // Server-enforced tenant boundary placed LAST so it cannot be overwritten
  filter.tenantId = { $eq: tenantId };

  return contactsCol
    .find(filter, {
      projection: { _id: 1, name: 1, email: 1, status: 1, tags: 1, createdAt: 1 },
      maxTimeMS: 3000, // Prevent slow-query DoS
    })
    .sort({ _id: -1 })
    .limit(parsed.limit)
    .toArray();
}

// Escape regex safely if prefix search is genuinely required
export function escapeRegex(literal: string): string {
  return literal.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}
```

### Safe Express Query Parsing Note
By default Express uses `qs`, which parses `?email[$ne]=x` into `{ email: { $ne: 'x' } }`. Zod rejects non-string objects immediately — and you can also reject any request body/query containing `$`-prefixed keys at the middleware edge as defense in depth.

---

## 4. Redis & Elasticsearch Hardening

- **Redis:** Always pass keys and values as array arguments (`redis.set(key, val)`); prefix every key with `tenant:{tenantId}:`; disable dangerous commands (`FLUSHALL`, `CONFIG`, `EVAL` if unused) via Redis ACLs; enforce TLS + authentication (`requirepass` / ACL users).
- **Elasticsearch / OpenSearch:** Never pass raw user DSL JSON to `_search`. Construct query AST strictly from typed DTOs; force a `term` filter for `tenantId` inside `bool.must`; disable inline scripting (`script.allowed_types: stored` or `none`).

---

## 5. Negative Test Cases

- [ ] Sending `{"email": {"$ne": null}}` or `{"email": {"$gt": ""}}` returns `400 Validation Failed`.
- [ ] Sending query string `?status[$ne]=archived` returns `400`.
- [ ] Sending `{"$where": "sleep(5000)"}` or `{"__proto__": {"isAdmin": true}}` is rejected (`400`).
- [ ] Passing `search=(a+)+b` completes in `< 50 ms` (zero ReDoS).
- [ ] Including `tenantId: "<other-tenant>"` in request body is rejected by `.strict()` and cannot leak data.

---

## 6. Audit Verification Items

- [ ] `security.javascriptEnabled: false` enabled on MongoDB deployments.
- [ ] Zero `$where`, `$function`, `mapReduce`, or raw user-supplied aggregation stages in codebase.
- [ ] `maxTimeMS` configured on user-facing MongoDB queries.
- [ ] Zero direct `req.body` / `req.query` spread into `find()`, `findOne()`, `updateOne()`, or `aggregate()`.
