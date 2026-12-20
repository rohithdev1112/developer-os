# Laravel Modular Architecture (Laravel 11+)

> **Scope:** Production architecture rules for modular monolith Laravel applications. Prevents "fat controller / god model / global-facade spaghetti" failure modes at scale.

---

## 1. Directory & Module Boundaries

Organize by business domain (bounded context), not by dumping hundreds of unrelated classes into `app/Models` and `app/Services`.

```text
app/
  Modules/
    Identity/
      Domain/          # Value objects, enums, policies, domain events (no HTTP/Eloquent leakage where practical)
      Application/     # Actions / UseCases, readonly DTOs, Contracts (interfaces)
      Infrastructure/  # Eloquent models, repositories, external SDK adapters, listeners
      Presentation/    # Controllers, FormRequests, API Resources, route files
      IdentityServiceProvider.php
    Billing/
      Domain/
      Application/
      Infrastructure/
      Presentation/
      BillingServiceProvider.php
    Shared/
      Domain/          # TenantId, Money, Clock, Base exceptions
      Infrastructure/  # Tenant context middleware, RFC 9457 exception renderer, logging processors
```

Dependency rule (enforced in CI with Deptrac):
- `Presentation` → `Application` → `Domain`
- `Infrastructure` → `Application` (implements contracts) + `Domain`
- `Domain` must **not** import `Illuminate\Http\*`, Controllers, FormRequests, or other modules' `Infrastructure` classes.
- Cross-module communication happens via public `Application` contracts or asynchronous Domain Events—never by reaching into another module's Eloquent models directly.

---

## 2. Strict Eloquent & Model Discipline

Enable strict mode in `AppServiceProvider::boot()` for non-production (and lazy-loading logging in production so regressions surface without crashing traffic):

```php
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Facades\DB;

Model::shouldBeStrict(! app()->isProduction());

if (app()->isProduction()) {
    Model::preventLazyLoading(false);
    Model::handleLazyLoadingViolationUsing(
        static function (Model $model, string $relation): void {
            logger()->warning('eloquent.lazy_loading_violation', [
                'model' => $model::class,
                'relation' => $relation,
            ]);
        },
    );
    DB::prohibitDestructiveCommands();
}
```

Mandatory model rules:
1. **Mass-assignment protection:** Always define explicit `$fillable` (never `$guarded = []`). Better yet, avoid `$model->fill($request->all())` completely—assign validated DTO properties explicitly.
2. **Typed casts:** Implement `protected function casts(): array` with backed enums, `immutable_datetime`, `encrypted` (where field-level encryption is required), and custom Money value object casts (integer minor units + currency).
3. **Explicit hidden attributes:** Define `$hidden` for secrets/tokens/hashes, and **always** serialize API responses through explicit `JsonResource` classes—never `return $model;` directly.
4. **No business logic in model hooks:** Avoid opaque side-effect chains in `creating`/`saved` observers. Trigger domain events explicitly from Application Actions inside/after DB transactions.
5. **No `env()` outside `config/*.php`:** Under `php artisan config:cache`, `env()` returns `null` everywhere outside config files. Always read typed config values via `config('billing.webhook_secret')`.

---

## 3. Request → DTO → Action → Resource Pipeline

Keep controllers thin (ideally 5–12 lines): authorize, validate via FormRequest, convert to immutable DTO, invoke single-responsibility Action, return API Resource.

```php
final class IssueInvoiceController
{
    public function __invoke(
        IssueInvoiceRequest $request,
        Invoice $invoice,
        IssueInvoiceAction $action,
    ): InvoiceResource {
        Gate::authorize('issue', $invoice);

        $issued = $action->execute($request->toDto($invoice));

        return new InvoiceResource($issued);
    }
}
```

### 3.1 FormRequest Rules
- Reject unknown unexpected fields when contracts are strict.
- Validate tenant membership on referenced foreign IDs (`Rule::exists('customers', 'id')->where('tenant_id', $tenantId)`), **never** bare `exists:customers,id` (prevents cross-tenant ID probing / IDOR).
- Provide a `toDto()` method returning a `final readonly class` DTO.
- Derive `tenant_id` and `user_id` exclusively from server-verified auth/tenant context—never trust request body fields.

### 3.2 Actions & Transactions
- Wrap multi-table mutations in `DB::transaction(function () { ... }, attempts: 3)` so deadlocks retry cleanly.
- Dispatch emails, webhooks, and external queue jobs with `afterCommit()` (or `ShouldDispatchAfterCommit` + transactional outbox) so rolled-back transactions never emit phantom side effects.
- Use `lockForUpdate()` on balance/inventory/sequence rows inside transactions to prevent lost updates and double spends.

---

## 4. Authorization & Multi-Tenant Isolation

1. **Every route group** carries explicit authentication middleware (`auth:sanctum` / OAuth / session) and verified tenant resolution middleware.
2. **Route model binding** must be scoped to the current tenant (custom binder or global scope) so `/api/v1/invoices/{id}` belonging to another tenant returns `404 Not Found` (avoiding resource enumeration) or `403` per API policy.
3. **Global Tenant Scope** applies fail-closed: if a tenant-scoped model is queried outside an explicit tenant context (and not inside an audited system bypass like `withoutTenantScope(reason: 'billing-reconciliation')`), throw an exception rather than returning all tenants' rows.
4. **Policies** cover every action (`viewAny`, `view`, `create`, `update`, `delete`, `issue`, `refund`). Deny by default.
5. **Admin impersonation / privileged routes** require dedicated role/ability checks, MFA freshness where applicable, and immutable audit logs recording both actor ID and effective tenant ID.

---

## 5. Exception Handling & RFC 9457 Responses

In `bootstrap/app.php`, map domain exceptions explicitly to RFC 9457 `application/problem+json` payloads:
- Include `type`, `title`, `status`, `detail` (safe, user-facing), `instance`, and `trace_id` (correlation ID).
- Never leak SQL text, model class names, file paths, or stack traces when `app.debug === false`.
- Return consistent `422` validation error arrays with field pointers; `401` unauthenticated; `403` unauthorized; `404` missing; `409` idempotency/state conflict; `429` rate limit with `Retry-After`.
- Validate `APP_DEBUG=false` in production deployment checks.

---

## 6. Routing, Caching & Console Hygiene

- Version APIs explicitly: `/api/v1/...`. Use `Route::middleware(['throttle:api'])` with per-tenant/per-user limiters—not solely IP-based limits (NATs break IP-only limiting; distributed bots bypass it).
- All closures in routes break `php artisan route:cache`—use invokable or tuple controller actions exclusively.
- Production build caches:
  ```bash
  php artisan config:cache
  php artisan route:cache
  php artisan event:cache
  php artisan view:cache
  ```
- For zero-downtime releases, cache routes/config inside the immutable release artifact or immediately prior to symlink flip (never leave stale cached config referencing old secrets or paths).
- Console commands must be idempotent, accept `--dry-run` for destructive/backfill operations, log structured JSON summaries, and return proper exit codes (`Command::SUCCESS` / `Command::FAILURE`).

---

## 7. Anti-Patterns to Reject in Code Review

- Querying Eloquent directly inside Blade templates or `JsonResource` closures (hidden N+1).
- `DB::table()->whereRaw("status = '{$status}'")` (SQL injection).
- Calling `Auth::id()` or `request()` inside Domain objects, Jobs, or queued Listeners (breaks in CLI/queue context; pass explicit immutable actor/tenant IDs in DTOs/job payloads).
- Storing Sanctum/JWT tokens in `localStorage` on web clients (use `HttpOnly`, `Secure`, `SameSite=Lax` cookies for first-party SPAs).
- `withoutGlobalScopes()` used casually without explicit re-scoping and audit justification.
- Committing `APP_KEY`, third-party tokens, or `.env` files.
- Running `php artisan migrate:fresh` or `db:seed` unconditionally in deploy scripts.
