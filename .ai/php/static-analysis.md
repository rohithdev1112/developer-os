# Static Analysis, Refactoring & Architecture Gates

> **Scope:** Automated code correctness, taint security, style, and architectural boundary enforcement using PHPStan, Psalm, Rector, Pint/PHP-CS-Fixer, and Deptrac.

---

## 1. PHPStan Configuration (Level Max + Strict Rules)

Standardize on `phpstan/phpstan`, `phpstan/phpstan-strict-rules`, and `phpstan/phpstan-deprecation-rules` (plus `larastan/larastan` for Laravel or `phpstan-symfony` for Symfony).

```neon
includes:
    - vendor/phpstan/phpstan-strict-rules/rules.neon
    - vendor/phpstan/phpstan-deprecation-rules/rules.neon
    - phar://phpstan.phar/conf/bleedingEdge.neon

parameters:
    level: max
    phpVersion: 80300
    paths:
        - app
        - src
        - tests
    tmpDir: var/cache/phpstan
    treatPhpDocTypesAsCertain: true
    checkMissingCallableSignature: true
    checkTooWideReturnTypesInProtectedAndPublicMethods: true
    checkUninitializedProperties: true
    rememberPossiblyImpureFunctionValues: true
    reportUnmatchedIgnoredErrors: true
    exceptions:
        check:
            missingCheckedExceptionInThrows: true
            tooWideThrowType: true
```

Rules:
- New repositories start directly at `level: max` (PHPStan 2.x level 10 / 1.x level 9+).
- `reportUnmatchedIgnoredErrors: true` prevents stale `@phpstan-ignore` annotations from accumulating.
- Use inline `@phpstan-ignore identifier.name (ticket-123: rationale)` instead of blanket `@phpstan-ignore-line`.
- Never regenerate a baseline to absorb new PR errors—baselines are **frozen** and only shrink during cleanup PRs. Track baseline error count in CI and fail if it increases.

---

## 2. Psalm & Security Taint Analysis

Run Psalm (`vimeo/psalm`) as a complementary gate specifically for **taint analysis** (tracking untrusted HTTP/DB inputs to SQL, shell, XSS, SSRF, and path traversal sinks) and immutable purity checks:

```xml
<?xml version="1.0"?>
<psalm
    errorLevel="1"
    resolveFromConfigFile="true"
    findUnusedBaselineEntry="true"
    findUnusedCode="true"
    strictBinaryOperands="true"
    xmlns="https://getpsalm.org/schema/config"
>
    <projectFiles>
        <directory name="src"/>
        <ignoreFiles>
            <directory name="vendor"/>
        </ignoreFiles>
    </projectFiles>
</psalm>
```

Run in CI:
```bash
vendor/bin/psalm --no-progress --show-info=false
vendor/bin/psalm --taint-analysis --no-progress
```

Annotate trust boundaries where sanitizers or validators exist (`@psalm-taint-escape sql`, `@psalm-taint-escape html`, `@psalm-taint-source input`) only when backed by provably safe encoding/validation.

---

## 3. Advanced PHPDoc Type Contracts

Where native PHP types are insufficient (array shapes, generics, assertions), use strict PHPStan/Psalm annotations—avoid untyped `array`:

```php
/**
 * @param non-empty-list<array{sku: non-empty-string, qty: positive-int, unitMinor: int<0, max>}> $items
 * @return array{subtotalMinor: int<0, max>, itemCount: positive-int}
 */
public function summarize(array $items): array { ... }

/**
 * @template T of object
 * @param class-string<T> $class
 * @phpstan-assert T $value
 */
public function assertInstanceOf(mixed $value, string $class): void
{
    if (! $value instanceof $class) {
        throw new \InvalidArgumentException(sprintf('Expected instance of %s.', $class));
    }
}
```

Use `@psalm-immutable` / `@phpstan-immutable` on pure value objects and `@phpstan-return list<string>` rather than `string[]` when JSON must encode as an array rather than an object.

---

## 4. Architectural Boundary Enforcement (Deptrac)

Prevent layering erosion automatically in CI via `qossmic/deptrac` (or Pest `arch()` tests in Laravel):

```yaml
deptrac:
  paths:
    - ./app/Modules
  layers:
    - name: Domain
      collectors:
        - type: directory
          value: app/Modules/[^/]+/Domain/.*
    - name: Application
      collectors:
        - type: directory
          value: app/Modules/[^/]+/Application/.*
    - name: Infrastructure
      collectors:
        - type: directory
          value: app/Modules/[^/]+/Infrastructure/.*
    - name: Presentation
      collectors:
        - type: directory
          value: app/Modules/[^/]+/Presentation/.*
  ruleset:
    Domain: []
    Application:
      - Domain
    Infrastructure:
      - Application
      - Domain
    Presentation:
      - Application
      - Domain
```

Any PR introducing an Eloquent model import inside `Domain/` or a Controller reference inside `Application/` fails the build immediately.

---

## 5. Automated Style & Upgrades

- **Formatter:** Run Laravel Pint (`"preset": "per"`) or `friendsofphp/php-cs-fixer` (`@PER-CS2.0`, `declare_strict_types`, `strict_param`, `ordered_imports`, `no_unused_imports`). CI runs `--dry-run --diff` / `--test` and blocks unformatted code.
- **Rector:** Maintain `rector.php` with `PHP_83` / `DEAD_CODE` / `CODE_QUALITY` / `TYPE_DECLARATION` sets. Run `vendor/bin/rector process --dry-run` in CI or during scheduled upgrade branches—review Rector diffs manually for subtle semantic changes (e.g., `empty()` conversions).

---

## 6. CI Execution Order & Performance

Order gates fast-to-slow so developers receive feedback within seconds:
1. `composer validate --strict` + `php -l` parallel syntax check
2. Pint / PHP-CS-Fixer `--dry-run`
3. Deptrac layer check
4. PHPStan (persisting `var/cache/phpstan` keyed by lockfile hash + config hash)
5. Psalm `--taint-analysis`
6. Pest / PHPUnit suite
7. `composer audit --locked`
