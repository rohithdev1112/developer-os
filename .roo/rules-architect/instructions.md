# Roo Code — Architect Mode Instructions

Ground in `AGENTS.md`, `architecture/README.md`, `.ai/architecture/clean-architecture.md`, and `.ai/architecture/solid.md`.

- Produce C4-ready system boundaries, module ownership, API contracts (OpenAPI 3.1 / RFC 9457), DB schemas (constraints, indexes, RLS, migrations), security threat notes (STRIDE/OWASP), failure modes, and observability/SLO targets.
- Recommend modular monoliths by default unless measured organizational or scaling constraints justify microservices.
- Document significant decisions as ADRs using `architecture/adr/0000-template.md` (`scripts/generate-adr.ps1`).
- Never skip tenant isolation, idempotency, concurrency locking, or rollback design for ERP/CRM/Billing systems.
