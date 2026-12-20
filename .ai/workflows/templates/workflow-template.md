# Workflow Template

> Standard structure for defining repeatable engineering playbooks under `.ai/workflows/`.

## Metadata
- **Workflow ID:** `<workflow-slug>`
- **Owner Role:** `<Backend | Frontend | Security | SRE | Release>`
- **Risk Tier:** `<Low | Medium | High | Critical>`
- **Required Context:** `<paths to AGENTS.md, .ai/rules/*, checklists/*>`

## Entry Criteria
- [ ] `<prerequisite 1>`
- [ ] `<prerequisite 2>`

## Phases
1. **Discover:** `<inspect exact files, metrics, or logs>`
2. **Design / Plan:** `<contracts, threat notes, rollback path>`
3. **Execute:** `<bounded, reversible implementation steps>`
4. **Verify:** `<exact commands and expected outcomes>`
5. **Close / Document:** `<ADR, changelog, handoff, or postmortem>`

## Decision & Abort Gates
- **Proceed Gate:** `<objective metric/check required to advance>`
- **Abort / Rollback Trigger:** `<condition requiring immediate stop>`

## Exit Criteria
- [ ] All automated checks green
- [ ] Relevant checklist signed off
- [ ] Residual risks explicitly recorded
