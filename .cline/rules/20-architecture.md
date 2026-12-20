# Cline Architecture Rules

Canonical specs: `.ai/architecture/clean-architecture.md`, `.ai/architecture/solid.md`, `.ai/standards/folder-structure.md`.

- Enforce unidirectional Clean Architecture dependencies (`domain <- application <- infrastructure/presentation`).
- Apply SOLID and isolate external providers behind typed ports/interfaces.
- Validate all inputs at boundaries; map domain errors to RFC 9457 responses.
- Use expand-contract zero-downtime migrations and Transactional Outbox for async events.
- Record non-trivial architectural decisions in `architecture/adr/`.
