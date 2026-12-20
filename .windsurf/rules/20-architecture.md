# Windsurf Architecture Rules

Canonical specs: `.ai/architecture/clean-architecture.md`, `.ai/architecture/solid.md`, `.ai/standards/folder-structure.md`.

- Follow Clean Architecture dependency direction (`domain <- application <- infrastructure/presentation`).
- Apply SOLID and extract ports/interfaces at persistence and external-integration boundaries.
- Keep controllers/Server Actions/routes thin; put business rules in cohesive use-cases/services; isolate persistence in repositories.
- Separate modular monolith domains explicitly (CRM, ERP, Billing, Auth, Notifications) with versioned events and Transactional Outbox.
- Use immutable double-entry ledger patterns for financial postings and finite state machines for ERP/CRM workflows.
- Emit ADRs under `architecture/adr/` for architectural tradeoffs or standard exceptions.
