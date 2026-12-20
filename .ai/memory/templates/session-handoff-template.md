# Session Handoff Template

> Populate at the end of a long AI session so the next session resumes with zero guesswork and zero hallucinated state.

## Handoff Metadata
- **Date / UTC:** `<YYYY-MM-DDTHH:MMZ>`
- **Branch / Commit:** `<branch @ short-sha>`
- **Active Task:** `<ticket-id + concise objective>`
- **Status:** `<in-progress | blocked | ready-for-review | done>`

## Verified Completed Work
- `<file path>` — `<exact change>`

## Files Modified (Uncommitted)
- `<git status --short summary>`

## Verification Executed
- `<command>` → `<exit code + summary>`

## NOT Verified Yet
- `<command / environment gap / manual test pending>`

## Next Exact Step
1. `<first concrete action for the next session>`
2. `<follow-up verification>`

## Open Risks / Decisions Needed
- `<ambiguity, blocker, or assumption requiring human confirmation>`
