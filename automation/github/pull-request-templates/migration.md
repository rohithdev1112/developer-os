## Migration Summary

<!-- Describe the schema, index, constraint, or data backfill change and which expand-contract phase this PR implements. -->

- **Tracking Issue / ADR:** `#`
- **Database Engine:** `PostgreSQL / MySQL / MongoDB`
- **Migration File(s):** 
- **Phase:** `Expand (additive) / Backfill / Contract (cleanup)`
- **Target Tables / Collections:** 

## Safety & Zero-Downtime Checklist

- [ ] Strictly reversible (down migration written and tested against realistic fixture data)
- [ ] Expand-contract compliant — no destructive `DROP COLUMN`, `DROP TABLE`, or breaking rename in the same release as code removal
- [ ] Zero long-held blocking table locks (`CREATE INDEX CONCURRENTLY`, lock timeout set, batched backfills)
- [ ] Explicit DB-layer constraints enforced (`NOT NULL`, `UNIQUE`, `FOREIGN KEY`, `CHECK`)
- [ ] Every foreign key, tenant filter, and high-cardinality predicate indexed
- [ ] Multi-tenant scope (`tenant_id`) preserved on new tables, indexes, and unique constraints
- [ ] Financial / ledger columns use integer minor units or `NUMERIC`/`DECIMAL` (never floats)
- [ ] Application code works safely with BOTH previous and new schema during rolling deploy

## Performance & Execution Plan

- **Estimated Row Count Affected:** 
- **Estimated Lock / Runtime Duration:** 
- **Lock Timeout / Statement Timeout:** 
- **Batch Size & Throttle (if backfill):** 
- **`EXPLAIN ANALYZE` Summary (key affected queries):** 

## Backup & Rollback Verification

- [ ] Pre-migration backup verified and restore rehearsal confirmed in staging
- [ ] Down migration executed and verified cleanly (`up -> down -> up`)
- [ ] Post-migration data integrity checks documented
- [ ] Rollback procedure:

## Required Approvals

- [ ] `@org/database-team` review requested
- [ ] `@org/sre-team` notified for high-volume or long-running production migrations
