# Engineering Rule Template

> Standard chassis for adding enforceable rules under `.ai/rules/<topic>.md`. Use RFC 2119 keywords (`MUST`, `MUST NOT`, `SHOULD`, `MAY`).

## Scope
Applies to `<file globs / layers / domains>`.

## Normative Rules
1. **`[R1]`** Code `MUST` `<verifiable invariant>`.
2. **`[R2]`** Code `MUST NOT` `<forbidden pattern>`.
3. **`[R3]`** New changes `SHOULD` `<recommended default>`.

## Compliant vs Non-Compliant Pattern
```text
# NON-COMPLIANT
<minimal exact anti-pattern>

# COMPLIANT
<minimal exact production pattern>
```

## Verification Gate
- **Automated Check:** `<eslint / phpstan / sql check / test>`
- **Manual Review Trigger:** `<what reviewer must verify>`

## Exceptions
Any deviation requires an approved ADR under `architecture/adr/` documenting compensating controls and expiry.
