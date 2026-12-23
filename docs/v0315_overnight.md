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
| Stage 3: bug fixes, each with its own switch | Committed, slow tests rerunning on the final code | `v0315-stage3-core` |
| Stage 3: 30% rule test | Done: cutoff rejected | `results/v0315_stage3/budget_rule_takeup.csv` |
| Stage 3: candidate refit | Done, every stop rule passed | `choice_model/config/v0315_candidate.R` |
| Stage 3: six policies, backcasts, held-out checks on the candidate | Running since 1:31 am | |
| Stage 4: ten-year baseline | Reading only | |

## Provisional choices to approve or reverse

1. **Drop the 30%-of-income cutoff.** Among units with no employer offer or Medicaid eligibility, 20% buy nongroup coverage when it costs 30-40% of income, against 27% at 20-30%. A real cutoff would push that near zero. The sample is thin: 134 units above the line, ratio 0.77 with a 95% interval of 0.45 to 1.22, and misreported income could blur a real cliff. To reverse: use `results/v0315_stage3/config_with_cutoff.R`, which has its own refit.
2. **Three bug fixes on:** the repeated family choice, the child's job offer, and tax liability counted once. To reverse: each has its own switch.
3. **Singles who share a tax return:** unchanged. Charging them the full contribution moves permanent credits from $41.24B to $42.35B.

## Next step

Compare the candidate's policies and backcasts with v0.3.10, then write `docs/v0315_stage3.md`.
