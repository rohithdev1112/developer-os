# SQL Injection Prevention Specification

> **Standards:** OWASP ASVS v4.0.3 V5.3.4 (Level 2), CWE-89.  
> **Scope:** PostgreSQL, MySQL/MariaDB, SQLite, raw SQL builders, ORMs (Prisma, Drizzle, TypeORM, Eloquent, PDO).

---

## 1. Threat Vectors

- Direct string interpolation or concatenation inside SQL queries (`WHERE email = '${email}'`).
- **Second-order SQLi:** Unsanitized string saved safely via parameterized `INSERT`, then later interpolated into a dynamic SQL report or trigger.
- **Dynamic identifier injection:** Parameter binding cannot bind table names, column names, `ORDER BY`, or `ASC`/`DESC` — concatenating them directly enables blind/time-based SQLi.
- **ORM escape-hatch traps:** `prisma.$queryRawUnsafe()`, `sequelize.literal()`, `knex.raw()`, `DB::raw()`, `whereRaw()`, `orderByRaw()`.
- **`LIKE` wildcard DoS:** Unescaped `%` and `_` enable expensive full-table regex/wildcard scans.
- **Stacked queries / comment truncation:** Missing strict query interfaces or overly privileged DB roles (`SUPERUSER`).

---

## 2. Hard Rules

1. **100% bound parameters** for every value in `SELECT`, `INSERT`, `UPDATE`, `DELETE`, and stored procedures.
2. **Closed allowlists** (exact `Map` / `switch` / `z.enum`) for every dynamic column name, table name, sort field, and sort direction.
3. **Zero `Unsafe` raw methods** (`$queryRawUnsafe`, `DB::raw($userInput)`, `sql.raw(userInput)`). Enforce via ESLint/Semgrep CI rule.
4. **Least-privilege DB role:** App runtime user holds only `SELECT, INSERT, UPDATE, DELETE` on required tables — **no** `SUPERUSER`, `DROP`, `ALTER`, `COPY ... PROGRAM`, or `FILE` privileges.
5. **Disable multiple statements** where driver supports it (e.g., MySQL `multipleStatements: false`, strict prepared statements `PDO::ATTR_EMULATE_PREPARES => false`).

---

## 3. Vulnerable vs Hardened Patterns

### TypeScript / PostgreSQL (`pg` & Prisma)
```ts
// VULNERABLE: Template literal SQL + unsafe ORDER BY
const bad = await prisma.$queryRawUnsafe(
  `SELECT id, name FROM users WHERE tenant_id = '${tenantId}' ORDER BY ${sortBy} ${sortDir}`,
);

// HARDENED: Tagged template parameterization + closed allowlist for ORDER BY
import { Prisma } from '@prisma/client';

const SORT_COLUMNS = new Map<string, Prisma.Sql>([
  ['created_at', Prisma.sql`created_at`],
  ['name', Prisma.sql`name`],
  ['total_minor', Prisma.sql`total_minor`],
]);

export async function listInvoices(params: {
  tenantId: string;
  search?: string;
  sortBy: string;
  sortDir: 'asc' | 'desc';
  limit: number;
}) {
  const safeSortCol = SORT_COLUMNS.get(params.sortBy);
  if (!safeSortCol) throw new Error('Invalid sort column');
  const safeDir = params.sortDir === 'asc' ? Prisma.sql`ASC` : Prisma.sql`DESC`;
  const safeLimit = Math.min(Math.max(Math.trunc(params.limit), 1), 100);

  // Escape LIKE wildcards explicitly
  const likePattern = params.search
    ? `%${params.search.replace(/[\\%_]/g, '\\$&')}%`
    : null;

  return prisma.$queryRaw<Array<{ id: string; number: string; total_minor: bigint }>>`
    SELECT id, number, total_minor
    FROM invoices
    WHERE tenant_id = ${params.tenantId}::uuid
      ${likePattern ? Prisma.sql`AND number ILIKE ${likePattern} ESCAPE '\'` : Prisma.empty}
    ORDER BY ${safeSortCol} ${safeDir}, id ASC
    LIMIT ${safeLimit}
  `;
}
```

### Node `pg` Driver (`$1, $2` Placeholders)
```ts
const res = await pool.query(
  'SELECT id, email FROM users WHERE tenant_id = $1 AND email = $2',
  [tenantId, normalizedEmail],
);
```

### PHP 8.3 / PDO & Laravel Eloquent
```php
<?php
declare(strict_types=1);

// Enforce real server-side prepared statements in PDO
$pdo = new PDO($dsn, $user, $password, [
    PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
    PDO::ATTR_EMULATE_PREPARES => false,
    PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
]);

// HARDENED: Allowlisted sort column + bound values
$allowedSorts = [
    'created_at' => 'created_at',
    'total_minor' => 'total_minor',
];
$sortCol = $allowedSorts[$request->query('sort', 'created_at')]
    ?? throw new InvalidArgumentException('Invalid sort column');
$sortDir = strtolower($request->query('dir', 'desc')) === 'asc' ? 'asc' : 'desc';

$invoices = Invoice::query()
    ->where('tenant_id', $tenantId)
    ->orderBy($sortCol, $sortDir)
    ->limit(min((int) $request->query('limit', 25), 100))
    ->get(['id', 'number', 'total_minor', 'status']);
```

---

## 4. Database Layer Hardening (PostgreSQL / MySQL)

- Enforce `SET LOCAL statement_timeout = '5000';` (5s) on OLTP queries to blunt time-based blind SQLi and slow queries.
- Use PostgreSQL `SECURITY INVOKER` by default; for any `SECURITY DEFINER` function, explicitly pin `SET search_path = pg_catalog, public;` and validate every argument.
- Never grant `app_user` access to `pg_read_file`, `pg_ls_dir`, or `dblink`.
- Use explicit column lists instead of `SELECT *`.

---

## 5. Negative Test Cases

- [ ] Filter/login input `' OR '1'='1' --` returns empty / `401` (zero rows leaked).
- [ ] Time-based payload `'; SELECT pg_sleep(5); --` returns immediately with no delay.
- [ ] `sort=name;DROP TABLE users` and `sort=(CASE WHEN 1=1 THEN id ELSE email END)` rejected with `400`.
- [ ] Search input `%` or `_` does not behave as unintended wildcard dump when escaped.
- [ ] Second-order payload saved as username `admin'--` executes cleanly without altering subsequent report query.

---

## 6. Audit Verification Items

- [ ] Semgrep/ESLint check confirms zero `$queryRawUnsafe`, `$executeRawUnsafe`, `DB::raw` with variables, or template-string SQL.
- [ ] `PDO::ATTR_EMULATE_PREPARES => false` set on all PHP PDO connections.
- [ ] Application DB user lacks DDL/SUPERUSER permissions (verified via `\du` / `SHOW GRANTS`).
- [ ] All `ORDER BY` / dynamic filter inputs mapped through closed allowlists.
