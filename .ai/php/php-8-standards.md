# PHP 8.3+ Language & Coding Standards

> **Scope:** Mandatory syntax, typing, immutability, formatting, and safety standards for all PHP 8.3+ code (compatible with PHP 8.4).

---

## 1. File Header & Strict Types

Every PHP source, test, migration, and script file **must** begin with `declare(strict_types=1);` immediately after the opening tag, followed by namespace and sorted imports.

```php
<?php

declare(strict_types=1);

namespace App\Billing\Domain;

use App\Shared\Domain\Currency;
use DateTimeImmutable;

use function array_map;
use function count;
use function sprintf;
```

Rules:
- Enforce UTF-8 encoding without BOM and Unix LF line endings (`\n`).
- Use PER-CS 2.0 (superseding PSR-12) for formatting, covering enums, constructor promotion, attributes, named arguments, `match`, and anonymous classes.
- Never close PHP files with `?>` (prevents accidental trailing whitespace corrupting HTTP headers or streamed responses).
- Sort imports alphabetically by group: classes, functions, constants.
- Prefer `final` by default for concrete classes unless designed explicitly as an extension point (with documented invariants and `@api` contract).

---

## 2. Type System & Signatures

### 2.1 Mandatory Native Types
- Declare explicit types on **every** parameter, return value, class property, and class constant (PHP 8.3 typed class constants).
- Use `void` for procedures that return nothing, `never` for functions that always throw or terminate.
- Prefer narrowest accurate type (`non-empty-string`, `positive-int`, `list<T>`, `array<string, mixed>` via PHPDoc alongside native `string`, `int`, `array`).
- Avoid `mixed` except at true untyped transport boundaries (raw JSON decoding, PSR-7 parsed body) immediately prior to validation.
- Use Disjunctive Normal Form (DNF) types `(Foo&Bar)|null` when intersection+union expresses the real contract rather than widening to `object|null`.

```php
final readonly class RetryPolicy
{
    public const int MAX_ALLOWED_ATTEMPTS = 10;

    /**
     * @param positive-int $maxAttempts
     * @param positive-int $baseDelayMs
     * @param positive-int $maxDelayMs
     */
    public function __construct(
        public int $maxAttempts = 5,
        public int $baseDelayMs = 250,
        public int $maxDelayMs = 30_000,
    ) {
        if ($this->maxAttempts > self::MAX_ALLOWED_ATTEMPTS) {
            throw new \InvalidArgumentException(
                sprintf('maxAttempts cannot exceed %d.', self::MAX_ALLOWED_ATTEMPTS),
            );
        }
        if ($this->baseDelayMs > $this->maxDelayMs) {
            throw new \InvalidArgumentException('baseDelayMs cannot exceed maxDelayMs.');
        }
    }
}
```

### 2.2 Attributes & `#[Override]`
- Mark every intentionally overridden method with `#[Override]` (PHP 8.3) so parent signature refactors fail at compile time instead of silently creating dead methods.
- Mark parameters accepting secrets with `#[\SensitiveParameter]` (PHP 8.2+) so stack traces redact passwords, tokens, API keys, and card numbers.

```php
public function authenticate(
    string $email,
    #[\SensitiveParameter] string $plainPassword,
): AuthenticatedUser {
    // Stack trace redacts $plainPassword if an exception is thrown below.
}
```

---

## 3. Immutable DTOs & Value Objects

- Default to `final readonly class` (PHP 8.2+) for DTOs, commands, queries, events, value objects, and config objects.
- Never pass associative arrays (`array $data`) across application or domain boundaries—hydrate a typed DTO at the boundary and pass the DTO inward.
- Do not mutate arrays or nested objects held inside a `readonly` class; store `DateTimeImmutable`, never `DateTime`.
- Use explicit static factory constructors (`fromArray`, `fromValidatedRequest`) when deserializing external payloads, rejecting unknown or wrong-typed keys.

```php
final readonly class CreateInvoiceCommand
{
    /**
     * @param non-empty-list<InvoiceLineInput> $lines
     */
    public function __construct(
        public TenantId $tenantId,
        public CustomerId $customerId,
        public Currency $currency,
        public array $lines,
        public IdempotencyKey $idempotencyKey,
        public DateTimeImmutable $dueAt,
    ) {}
}
```

### 3.1 Financial & Temporal Precision
- **Money:** Represent as integer minor units (`int` cents) paired with ISO 4217 currency, or `brick/money` / `bcmath` with explicit rounding mode (`RoundingMode::HALF_UP` / `HALF_EVEN` defined per jurisdiction). **Zero `float` math for money, tax, FX, or percentages.**
- **Time:** Always store and compute in UTC using `DateTimeImmutable`. Inject `Psr\Clock\ClockInterface` (PSR-20) instead of calling `new DateTimeImmutable('now')` or `time()` inside domain logic so tests are deterministic.

---

## 4. Backed Enums & Exhaustive `match`

- Use backed enums (`enum InvoiceStatus: string`) for all finite domain states, roles, event types, and error codes.
- Always prefer `match` over `switch`—`match` enforces strict identity (`===`), returns a value, prevents accidental fallthrough, and throws `UnhandledMatchError` on unhandled cases.
- Avoid `default` branches when matching over closed enums so adding a new enum case triggers a static analysis error everywhere it must be handled.

```php
enum InvoiceStatus: string
{
    case Draft = 'draft';
    case Issued = 'issued';
    case Paid = 'paid';
    case Voided = 'voided';

    public function canTransitionTo(self $next): bool
    {
        return match ($this) {
            self::Draft => $next === self::Issued || $next === self::Voided,
            self::Issued => $next === self::Paid || $next === self::Voided,
            self::Paid, self::Voided => false,
        };
    }
}
```

---

## 5. Error Handling & JSON

- Use `json_decode($raw, associative: true, depth: 32, flags: JSON_THROW_ON_ERROR)` and `json_encode($payload, flags: JSON_THROW_ON_ERROR | JSON_UNESCAPED_SLASHES)`.
- Pre-validate untrusted JSON payloads with `json_validate()` (PHP 8.3) when you only need syntactic validity before routing/persisting without allocating a full decoded PHP array (protects memory against oversized payloads).
- Never silence errors with `@` (except tightly scoped POSIX calls where `error_get_last()` is checked immediately, documented with rationale).
- Never write empty `catch (\Throwable) {}` blocks. Catch the most specific exception type, add context or map to a domain/RFC 9457 error, and rethrow or log at the single handling boundary.
- Always check `=== false` or strict types for PHP stdlib functions returning `false` on error (`file_get_contents`, `hash_hmac`, `preg_match`, `fopen`).

---

## 6. Security-Sensitive Language Primitives

| Task | Required | Forbidden |
|---|---|---|
| Password hashing | `password_hash($p, PASSWORD_ARGON2ID, ...)` + `password_verify()` + `password_needs_rehash()` | `md5()`, `sha1()`, `hash('sha256', $p)`, custom salts |
| Token / signature comparison | `hash_equals($expected, $actual)` | `===`, `==`, `strcmp()` |
| Cryptographic randomness | `random_bytes()`, `random_int()`, `bin2hex(random_bytes(32))` | `rand()`, `mt_rand()`, `uniqid()`, `microtime()` |
| Deserialization | `json_decode(..., JSON_THROW_ON_ERROR)` + schema hydration | `unserialize()` on any untrusted or DB-tamperable input |
| Shell execution | Avoid; if mandatory, `Symfony\Component\Process\Process` with array args (no shell) | `exec()`, `system()`, `shell_exec()`, `passthru()`, backticks with interpolated input |
| Regex | Bounded quantifiers (avoid ReDoS) + check `preg_last_error()` | User-supplied regex patterns or `/e` style evals |

---

## 7. Forbidden Legacy Patterns

- Loose comparisons (`==`, `!=`, `switch`) without explicit strict mode (`in_array($x, $list, true)`).
- `empty()` on strings/ints where `'0'`, `0`, or `''` have distinct semantics—compare explicitly (`$val === null || $val === ''`).
- `extract()`, variable variables (`$$name`), `eval()`, `create_function()`, `call_user_func()` with untrusted strings.
- Dynamic properties on classes (deprecated in PHP 8.2; do not silence with `#[AllowDynamicProperties]`).
- Global mutable state (`global $x`, unguarded mutable `static` caches, `$_SESSION`/`$_POST` accessed deep inside services).
- Suppressing PHP 8.3/8.4 deprecation warnings in error reporting rather than fixing the code.
- Implicit nullable parameters (`function foo(string $x = null)` — deprecated in PHP 8.4; always write `?string $x = null`).
