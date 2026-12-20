# PDO & SQL Security Standards

> **Scope:** Mandatory rules for all direct PDO database access, custom repositories, query builders, migrations, and reporting scripts targeting PostgreSQL or MySQL/MariaDB.

---

## 1. Hardened PDO Connection Factory

Never rely on PHP's insecure PDO defaults (`ATTR_EMULATE_PREPARES` defaults to `true` on MySQL, permitting multi-statement edge cases and type coercion bugs; `ERRMODE_SILENT` silently drops failures in older PHP configs).

```php
<?php

declare(strict_types=1);

namespace App\Shared\Infrastructure\Database;

use PDO;

final readonly class PdoFactory
{
    public static function createPostgres(
        string $dsn,
        string $username,
        #[\SensitiveParameter] string $password,
        string $applicationName,
        int $connectTimeoutSeconds = 5,
    ): PDO {
        $pdo = new PDO(
            dsn: $dsn, // Must include sslmode=verify-full;sslrootcert=/etc/ssl/certs/... in prod
            username: $username,
            password: $password,
            options: [
                PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
                PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
                PDO::ATTR_EMULATE_PREPARES => false,
                PDO::ATTR_STRINGIFY_FETCHES => false,
                PDO::ATTR_TIMEOUT => $connectTimeoutSeconds,
                PDO::ATTR_PERSISTENT => false, // Avoid leaked transaction/session state across requests
            ],
        );

        // Enforce UTC and bounded query/lock waits at session level.
        $pdo->exec("SET TIME ZONE 'UTC'");
        $pdo->exec("SET statement_timeout = '15000'");
        $pdo->exec("SET lock_timeout = '3000'");
        $pdo->exec('SET idle_in_transaction_session_timeout = 30000');

        $stmt = $pdo->prepare("SELECT set_config('application_name', :app, false)");
        $stmt->execute(['app' => $applicationName]);

        return $pdo;
    }

    public static function createMysql(
        string $dsn,
        string $username,
        #[\SensitiveParameter] string $password,
        string $sslCaPath,
    ): PDO {
        return new PDO(
            dsn: $dsn, // Must specify charset=utf8mb4 (never utf8)
            username: $username,
            password: $password,
            options: [
                PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
                PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
                PDO::ATTR_EMULATE_PREPARES => false,
                PDO::ATTR_STRINGIFY_FETCHES => false,
                PDO::ATTR_PERSISTENT => false,
                PDO::MYSQL_ATTR_MULTI_STATEMENTS => false,
                PDO::MYSQL_ATTR_SSL_CA => $sslCaPath,
                PDO::MYSQL_ATTR_SSL_VERIFY_SERVER_CERT => true,
                PDO::MYSQL_ATTR_INIT_COMMAND => "SET time_zone = '+00:00', sql_mode = 'STRICT_TRANS_TABLES,NO_ENGINE_SUBSTITUTION,ERROR_FOR_DIVISION_BY_ZERO,NO_ZERO_DATE'",
            ],
        );
    }
}
```

Key invariants:
- `PDO::ATTR_PERSISTENT => false` (use PgBouncer / ProxySQL for pooling instead; persistent PDO leaks temp tables, locks, and open transactions under FPM).
- TLS certificate verification **enabled** (`sslmode=verify-full` / `MYSQL_ATTR_SSL_VERIFY_SERVER_CERT => true`) for any non-localhost network hop.
- Least-privilege DB role: application runtime user has `SELECT/INSERT/UPDATE/DELETE` only—no `DROP`, `ALTER`, `SUPER`, `FILE`, or `GRANT` (migrations run with a separate deploy credential).

---

## 2. Parameterization Rules

### 2.1 Values: Always Bound
Bind every runtime value with explicit PDO types (`PARAM_INT`, `PARAM_STR`, `PARAM_BOOL`, `PARAM_NULL`). Never concatenate or interpolate variables into SQL strings.

```php
$stmt = $pdo->prepare(
    'SELECT id, invoice_number, total_minor, currency, status
       FROM invoices
      WHERE tenant_id = :tenant_id
        AND id = :invoice_id
      LIMIT 1',
);
$stmt->bindValue(':tenant_id', $tenantId->toString(), PDO::PARAM_STR);
$stmt->bindValue(':invoice_id', $invoiceId->toString(), PDO::PARAM_STR);
$stmt->execute();

/** @var array<string, mixed>|false $row */
$row = $stmt->fetch();
```

### 2.2 Dynamic Identifiers (`ORDER BY`, Columns, Tables)
SQL placeholders cannot bind column names, table names, or sort directions. Map user tokens through a strict `match` / constant allow-list—never interpolate or rely on regex stripping.

```php
$sortColumn = match ($request->sortField) {
    'created_at' => 'created_at',
    'total' => 'total_minor',
    'due_at' => 'due_at',
    default => throw new ValidationException(['sort' => 'Unsupported sort field.']),
};

$sortDirection = match ($request->sortDir) {
    'asc' => 'ASC',
    'desc' => 'DESC',
    default => throw new ValidationException(['dir' => 'Unsupported sort direction.']),
};
```

### 2.3 Dynamic `IN (...)` Clauses
Generate positional placeholders from count and verify non-empty input (empty `IN ()` is a SQL syntax error). Bound maximum batch size (e.g., `<= 500` items).

```php
if ($ids === []) {
    return [];
}
if (count($ids) > 500) {
    throw new ValidationException(['ids' => 'Maximum 500 IDs per request.']);
}

$placeholders = implode(', ', array_fill(0, count($ids), '?'));
$sql = "SELECT id, status FROM invoices WHERE tenant_id = ? AND id IN ({$placeholders})";
$stmt = $pdo->prepare($sql);
$stmt->execute([$tenantId->toString(), ...$ids]);
```

On PostgreSQL, prefer `WHERE id = ANY(:ids::uuid[])` with a single bound array literal—keeps the prepared statement plan cache fixed regardless of array size.

### 2.4 `LIKE` / `ILIKE` Pattern Escaping
Escape wildcard characters (`\`, `%`, `_`) before wrapping in `%...%`, and specify `ESCAPE '\'` explicitly so user input containing `%` cannot cause unintended broad scans or DoS.

```php
$escaped = str_replace(['\\', '%', '_'], ['\\\\', '\\%', '\\_'], $term);
$stmt = $pdo->prepare(
    "SELECT id, name FROM customers WHERE tenant_id = :tenant_id AND name ILIKE :q ESCAPE '\\' LIMIT 50",
);
$stmt->execute(['tenant_id' => $tenantId->toString(), 'q' => "%{$escaped}%"]);
```

---

## 3. Transactions & Deadlock Retry

- Keep transactions short—never perform HTTP requests, email sends, file uploads, or sleep inside an open transaction.
- Handle serialization failures and deadlocks (`SQLSTATE 40001` on PostgreSQL, `40001` / error `1213` on MySQL) with bounded exponential backoff + jitter (max 3 attempts).
- Always roll back safely inside `catch (\Throwable $e)` checking `$pdo->inTransaction()` before calling `rollBack()` so a secondary exception doesn't mask the root cause.
- Lock rows in deterministic primary-key order across competing workflows (`SELECT ... ORDER BY id FOR UPDATE`) to eliminate circular deadlocks.

---

## 4. Tenant Isolation & Pagination

- **Every** query against a multi-tenant table must include `tenant_id = :tenant_id` in its `WHERE` clause (and reinforced by PostgreSQL Row-Level Security via `SET LOCAL app.current_tenant_id = ...` inside transactions as defense in depth).
- Never use `SELECT *` in production code—name columns explicitly so schema changes or newly added secret columns cannot leak into payloads or break hydration.
- Enforce keyset (cursor) pagination on list endpoints (`WHERE tenant_id = :t AND (created_at, id) < (:c, :id) ORDER BY created_at DESC, id DESC LIMIT :limit`) rather than deep `OFFSET`. Cap `:limit` server-side (e.g., max `100`).
- Stream large exports/reports using server-side cursors (PostgreSQL `DECLARE ... CURSOR` inside a transaction) or unbuffered queries (`PDO::MYSQL_ATTR_USE_BUFFERED_QUERY => false` on a dedicated connection) to stay inside PHP memory limits.

---

## 5. Error Mapping & Logging Safety

- Catch `PDOException` at the repository boundary and inspect `$e->errorInfo[0]` (SQLSTATE) to map domain-meaningful conflicts:
  - `23505` (PG) / `23000`+`1062` (MySQL) → `ConflictException` (duplicate unique key).
  - `23503` (PG) / `23000`+`1452` (MySQL) → `ValidationException` / `NotFoundException` (FK violation).
  - `22P02` (PG invalid UUID/int syntax) → `ValidationException` or `NotFoundException`.
- Log query template + duration + SQLSTATE internally; **never** log raw bound parameter values containing passwords, tokens, PII, or payment details, and **never** expose SQL text or constraint names to API clients.
