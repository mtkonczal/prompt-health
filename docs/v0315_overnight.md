# v0.3.15 overnight log, December 23, 2026

For the 8 am pause. Updated after each step, so it is current even if work stops early.

## Rules for the night

- v0.3.10 is not touched. Nothing is tuned to CBO, Urban, RAND or the backcasts. No push, no PR.
- Every model change has a switch that is off by default. Each stage has its own local branch.
- Finished steps are committed as they pass their tests. No long run starts after about 7:10 am.

## Status

| Step | State | Where |
|---|---|---|
| Stage 1: projection fixes | Committed | `fc5e6fb`, `docs/v0315_stage1.md` |
| Stage 2: faster solver | Committed | `ebb578e`, `docs/v0315_stage2.md` |
| Stage 3: bug fixes, measured one at a time | Running since 12:37 am, not committed | `v0315-stage3-core` |
| Stage 3: provisional choices and candidate refit | Not started | |
| Stage 4: ten-year baseline | Not started | |

## Provisional choices to approve or reverse

None made yet.

## Next step

Read the one-at-a-time measurements, then test and commit the stage 3 fixes.
