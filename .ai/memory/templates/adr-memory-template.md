# ADR Memory Entry Template

> Compact AI-readable summary linking to the full ADR in `architecture/adr/`. Do not duplicate full prose.

## Entry Format

| Field | Value |
|---|---|
| **ID** | `ADR-<NNNN>` |
| **Status** | `<Proposed | Accepted | Deprecated | Superseded by ADR-NNNN>` |
| **Date** | `<YYYY-MM-DD>` |
| **Decision** | `<One crisp imperative sentence stating the locked choice>` |
| **Rationale** | `<Primary engineering/security/cost driver>` |
| **Constraints Imposed** | `<Rule agents must enforce because of this ADR>` |
| **Rejected Alternatives** | `<Option A (reason); Option B (reason)>` |
| **Source File** | `architecture/adr/<NNNN-slug>.md` |

## Agent Rule
When modifying code affected by an `Accepted` ADR, comply strictly with **Constraints Imposed**. Do not silently reverse an ADR — propose a superseding ADR first.
