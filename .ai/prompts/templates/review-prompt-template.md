# Review Prompt Template (PR / Security / Architecture)

> Reusable prompt chassis for high-signal, severity-ranked technical reviews.

## Role
Act as a Staff Engineer & AppSec Reviewer auditing `<DIFF_OR_MODULE>`.

## Required Grounding
- `AGENTS.md`
- `.ai/reviews/pr-review.md`
- `.ai/security/owasp-api-top10.md`
- `.ai/memory/forbidden-patterns.md`

## Review Order (Stop Bike-Shedding)
1. Security, auth/authz, tenant isolation, injection, secrets
2. Correctness, concurrency, idempotency, money/rounding, error paths
3. Database performance, indexing, lock safety, migrations
4. Clean Architecture boundaries, SOLID, duplication
5. Test coverage (especially negative/edge/race cases)

## Output Schema (Strict)
Emit findings sorted by severity: `BLOCKER` → `HIGH` → `MEDIUM` → `LOW` → `NIT`.

For each finding:
- **Severity:** `<LEVEL>`
- **Location:** `<file:line>`
- **Issue:** `<concrete defect>`
- **Exploit / Failure Scenario:** `<exact failure mode>`
- **Remediation:** `<minimal exact fix>`

End with: **Merge Verdict** (`APPROVE` | `APPROVE WITH NITS` | `REQUEST CHANGES`) and **Unverified Gaps**.
