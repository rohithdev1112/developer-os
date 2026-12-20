# Composer & PHP Supply-Chain Hygiene

> **Scope:** Dependency management, lockfile integrity, registry security, vulnerability scanning, and deterministic CI/production builds for PHP projects.

---

## 1. Hardened `composer.json` Baseline

```json
{
  "require": {
    "php": "^8.3",
    "ext-json": "*",
    "ext-mbstring": "*",
    "ext-pdo": "*",
    "ext-pdo_pgsql": "*"
  },
  "config": {
    "platform": {
      "php": "8.3.14"
    },
    "secure-http": true,
    "sort-packages": true,
    "optimize-autoloader": true,
    "classmap-authoritative": true,
    "apcu-autoloader": true,
    "allow-plugins": {
      "pestphp/pest-plugin": true,
      "phpstan/extension-installer": true
    },
    "audit": {
      "abandoned": "fail",
      "block-insecure": true
    },
    "preferred-install": {
      "*": "dist"
    }
  },
  "scripts": {
    "lint": "vendor/bin/pint --test",
    "analyse": "vendor/bin/phpstan analyse --memory-limit=1G",
    "test": "vendor/bin/pest",
    "security": "composer audit --locked --format=plain"
  }
}
```

Key controls:
- **`platform.php`:** Pin to the exact minor/patch version deployed in production so dependency resolution never pulls PHP 8.4-only packages onto an 8.3 host (or dev machines with newer PHP).
- **`secure-http: true`:** Forbids plaintext HTTP package downloads.
- **`allow-plugins`:** Explicit object allow-list (never `true` wildcard). Rejects unexpected arbitrary PHP plugin code execution during `composer install`.
- **`audit.abandoned: "fail"` & `block-insecure: true`:** Prevents installing packages with known CVEs or unmaintained status.
- **Explicit `ext-*` requirements:** Declaring required PHP extensions catches missing runtime extensions before production deploy.
- **`classmap-authoritative` & `apcu-autoloader`:** Applied in production builds (`composer install --no-dev --classmap-authoritative --apcu-autoloader`) to eliminate `file_exists()` syscalls. Disable `classmap-authoritative` during local dev if dynamic file generation occurs.

---

## 2. Lockfile & Version Constraint Discipline

- **Applications:** Commit `composer.lock` unconditionally. CI and production installs **must** run `composer install --prefer-dist --no-interaction --no-progress` (never `composer update` in CI/CD).
- **Reusable libraries:** Do not commit `composer.lock`; test in CI against both `--prefer-lowest` and highest compatible versions to verify declared constraints actually work.
- Use caret constraints (`^3.2`) for semver-compliant packages; avoid `*`, `dev-main`, or unpinned VCS commits. When a hotfix fork is temporarily required, pin an exact 40-char Git commit SHA, document a removal ticket, and mirror internally.
- Never install dev/debug tooling (`xdebug`, `phpstan`, `laravel/telescope` in non-gated mode, `symfony/var-dumper`, `faker`) into `require`—strictly `require-dev`.

---

## 3. Private Registry & Authentication Security

- Never commit `auth.json` or embed tokens in `composer.json` repository URLs (`https://token@gitlab...`).
- Inject private Packagist / GitHub / GitLab tokens in CI via the `COMPOSER_AUTH` environment variable or temporary scoped deploy tokens with read-only permissions.
- Configure explicit `"canonical": false` or repository priority pinning (`"only": ["acme/*"]`) so a public Packagist package with the same name cannot execute a dependency confusion attack against internal packages.

```json
{
  "repositories": [
    {
      "type": "composer",
      "url": "https://packages.internal.example.com",
      "only": ["acme/*"]
    }
  ]
}
```

---

## 4. CI Security, License & SBOM Gates

Run on every PR and nightly scheduled job (catches newly disclosed CVEs without code changes):

```bash
composer validate --strict --no-check-all
composer audit --locked --format=json > composer-audit.json
```

Recommended layered controls:
1. **Advisory enforcement:** `composer audit --locked` fails on known CVEs (Packagist Security Advisories + FriendsOfPHP) and abandoned packages.
2. **SBOM generation:** Emit CycloneDX SBOM per release artifact (`cyclonedx/cyclonedx-php-composer`) and store alongside signed build artifacts for incident blast-radius queries.
3. **License compliance:** Maintain an explicit allow-list (MIT, BSD-2/3, Apache-2.0, ISC, LGPL-2.1/3 where dynamically used) and block incompatible copyleft (AGPL/GPL) in proprietary software.
4. **Automated updates:** Use Renovate or Dependabot with grouped patch/minor PRs, cooldown window (e.g., 3–7 days for non-security updates to avoid poisoned fresh releases), and full CI + static analysis verification before merge.
5. **Untrusted build hygiene:** Pass `--no-scripts` when inspecting or installing untrusted PR forks, then run only explicitly reviewed build scripts after inspection.

---

## 5. Production Install Checklist

```bash
composer install \
  --no-dev \
  --prefer-dist \
  --no-interaction \
  --no-progress \
  --optimize-autoloader \
  --classmap-authoritative \
  --apcu-autoloader \
  --no-scripts
# Then run only explicit, audited post-install build commands (e.g., package discovery / asset manifest)
```

Verify post-build:
- No `require-dev` binaries remain in `vendor/bin/` on production hosts.
- `vendor/` is owned by deploy user and read-only (`0755` dirs / `0644` files) to the PHP-FPM runtime user.
- Checksum of `composer.lock` matches the build artifact recorded in CI metadata.
