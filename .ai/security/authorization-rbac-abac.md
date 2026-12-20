# Authorization Specification (RBAC, ABAC & Ownership)

> **Standards:** OWASP ASVS v4.0.3 V4 (Level 2), OWASP API1:2023 (BOLA), OWASP API5:2023 (BFLA).  
> **Core Principle:** Deny by default. Authenticate who the caller is; **authorize** whether that caller may perform *this action* on *this resource* in *this tenant* right now.

---

## 1. Threat Vectors

- **Horizontal privilege escalation (IDOR/BOLA):** User A reads/updates/deletes User B's record by guessing or swapping an ID.
- **Vertical privilege escalation (BFLA):** Standard member invokes `/api/v1/admin/*` or `DELETE` endpoints directly.
- **Cross-tenant leakage:** Missing `tenantId` predicate exposes Tenant B data to Tenant A.
- **Stale privilege caching:** Revoked role or deactivated user retains access until JWT expires.
- **Attribute spoofing:** Client sends `departmentId`, `ownerId`, `tenantId`, or `approvalStatus` in request body to satisfy an ABAC rule.
- **Confused deputy in background jobs:** Worker executes an action without re-checking the triggering actor's scope and tenant boundary.

---

## 2. Authorization Model Selection

| Model | Use When | Example |
|---|---|---|
| **RBAC** | Coarser organizational roles | `owner`, `admin`, `billing_manager`, `member`, `viewer` |
| **Permission-based RBAC** | Fine-grained decoupled gates (preferred over checking role names) | `invoices:read`, `invoices:approve`, `users:invite` |
| **ABAC** | Contextual/attribute rules | "Manager can approve invoices `< $10,000` within their own `departmentId` during active employment" |
| **ReBAC / Ownership** | Resource hierarchies & sharing | Document owner, team member, project collaborator |

**Never scatter `if (user.role === 'admin' || user.role === 'owner')` across controllers.** Check atomic **permissions** and **policy functions** in one central authorization layer.

---

## 3. Hardened Policy Engine Pattern (TypeScript)

```ts
export type Permission =
  | 'invoices:read'
  | 'invoices:read:any'
  | 'invoices:create'
  | 'invoices:approve'
  | 'invoices:delete'
  | 'users:manage'
  | 'audit:read';

export interface AuthContext {
  readonly userId: string;
  readonly tenantId: string;
  readonly permissions: ReadonlySet<Permission>;
  readonly departmentId: string;
  readonly mfaVerified: boolean;
}

export interface InvoiceResource {
  readonly id: string;
  readonly tenantId: string;
  readonly ownerId: string;
  readonly departmentId: string;
  readonly status: 'draft' | 'pending_approval' | 'approved' | 'void';
  readonly totalMinor: bigint;
}

export function canApproveInvoice(actor: AuthContext, invoice: InvoiceResource): boolean {
  // 1. Tenant boundary ALWAYS first
  if (actor.tenantId !== invoice.tenantId) return false;

  // 2. Explicit permission check
  if (!actor.permissions.has('invoices:approve')) return false;

  // 3. Separation of duties: creator cannot self-approve
  if (actor.userId === invoice.ownerId) return false;

  // 4. Workflow state invariant
  if (invoice.status !== 'pending_approval') return false;

  // 5. ABAC: step-up MFA + department + monetary limit
  const HIGH_VALUE_THRESHOLD_MINOR = 1_000_000n; // $10,000.00
  if (invoice.totalMinor >= HIGH_VALUE_THRESHOLD_MINOR && !actor.mfaVerified) {
    return false;
  }

  return actor.permissions.has('invoices:read:any') || actor.departmentId === invoice.departmentId;
}
```

---

## 4. Vulnerable vs Hardened: Controller & Laravel Policy

### TypeScript / Express
```ts
// VULNERABLE: Role check omitted on write; checks only "is logged in"
app.delete('/api/v1/projects/:id', requireAuth, async (req, res) => {
  await db.project.delete({ where: { id: req.params.id } });
  res.status(204).end();
});

// HARDENED: Deny-by-default permission + tenant + ownership atomic query
app.delete('/api/v1/projects/:id', requireAuth, requirePermission('projects:delete'), async (req, res) => {
  const { id } = uuidParamSchema.parse(req.params);
  const deleted = await db.project.deleteMany({
    where: {
      id,
      tenantId: req.auth.tenantId,
      ...(req.auth.permissions.has('projects:delete:any') ? {} : { ownerId: req.auth.userId }),
    },
  });
  if (deleted.count === 0) {
    return res.status(404).json({ type: 'https://errors.example.com/not-found', title: 'Not Found', status: 404 });
  }
  await auditLog.record({ action: 'project.deleted', actorId: req.auth.userId, tenantId: req.auth.tenantId, targetId: id });
  return res.status(204).end();
});
```

### PHP 8.3 / Laravel Policy
```php
<?php
declare(strict_types=1);

namespace App\Policies;

use App\Models\Invoice;
use App\Models\User;

final class InvoicePolicy
{
    public function view(User $user, Invoice $invoice): bool
    {
        if ($user->tenant_id !== $invoice->tenant_id) {
            return false;
        }
        return $user->hasPermission('invoices:read:any')
            || $invoice->owner_id === $user->id;
    }

    public function approve(User $user, Invoice $invoice): bool
    {
        return $user->tenant_id === $invoice->tenant_id
            && $user->hasPermission('invoices:approve')
            && $invoice->owner_id !== $user->id
            && $invoice->status === 'pending_approval';
    }
}
```

---

## 5. Returning `403` vs `404`

- **Cross-tenant or non-owner private object lookup:** Return **`404 Not Found`** so attackers cannot enumerate whether a UUID exists in another tenant.
- **Function-level permission failure (caller lacks role/permission for the route itself):** Return **`403 Forbidden`** (e.g., member calling `POST /api/v1/admin/users`).

---

## 6. Default-Deny Route Auditing & Fail-Closed Rules

- Require every route to declare an authZ policy (`requirePermission(...)`) or explicit `publicRoute()` marker; run a CI test that iterates the Express/Next.js/Laravel route table and fails on unlabeled routes.
- When policy evaluation throws an unexpected error or times out, **always fail closed** (deny access, log alert).
- Never trust authorization claims stored inside long-lived tokens without a fast revocation mechanism (`tokenVersion` or Redis session/permission epoch).
- Re-check authorization for **batch endpoints** (`POST /api/v1/invoices/bulk-delete`) against *every single ID* in the array inside the transaction — reject or omit unauthorized IDs rather than granting access if the first ID passes.

---

## 7. Negative Test Cases

- [ ] Matrix test across all roles (`anonymous`, `viewer`, `member`, `billing`, `admin`, `other_tenant_admin`) on every endpoint.
- [ ] Self-approval test: creator attempting to approve own invoice returns `403`.
- [ ] Bulk-action test: array `[ownValidId, otherTenantId]` never modifies `otherTenantId`.
- [ ] Revoked-role test: demoted user calling admin endpoint immediately receives `403` (zero stale cache bypass).
- [ ] Separation of duties test: API returns `403` for high-value action when `mfaVerified` is `false`.

---

## 8. Audit Verification Items

- [ ] Centralized authorization policy module exists; zero ad-hoc string role checks scattered in handlers.
- [ ] Route inventory test proves zero accidentally unprotected private routes.
- [ ] Authorization denials (`403`) emit structured audit logs with `actorId`, `tenantId`, `permission`, and `targetId`.
- [ ] Database RLS provides a second independent tenant-isolation layer.
