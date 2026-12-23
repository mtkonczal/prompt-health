# v0.3.15 overnight log, December 23, 2026

For the 8 am pause. Updated after each step, so it is current even if work stops early.

## Rules for the night

- v0.3.10 is not touched. Nothing is tuned to CBO, Urban, RAND or the backcasts. No push, no PR.
- Every model change has a switch or setting whose default leaves v0.3.10 unchanged. Each stage has its own local branch.
- Finished steps are committed as they pass their tests. No long run starts after about 7:10 am.

## Status

| Step | State | Where |
|---|---|---|
| Stage 1: projection fixes | Committed | `docs/v0315_stage1.md` |
| Stage 2: faster solver | Committed | `docs/v0315_stage2.md` |
| Stage 3: bug fixes, 30% rule, refit, six policies, backcasts | Committed; candidate needs your approval | `docs/v0315_stage3.md` |
| Stage 4: employer premium path option | Committed, off by default | `54580a0` |
| Stage 4: ten-year baseline and permanent credits | Committed. Coverage matches CBO; cost is 42% higher ($464B against $326B, 2027-2035) | `docs/v0315_stage4.md` |
| Stage 4: the same with gradual employer response | Done. $444B, still 36% above CBO | `docs/v0315_stage4.md` |
| Stage 5: ten-year public option | Exploratory only, no decision rules written. Saves $264B over 2028-2036, but moves 3.0M to 5.3M people out of employer coverage; RAND has 0.4M or fewer | `results/v0315_stage4/public_option_exploratory_2028_2036.csv` |
| Second-agent review of the stage 3 and 4 code | Running | |

## Decisions for you

1. **Replace the 30%-of-income rule with "a plan must cost less than all of income."** The take-up data reject 30%, on a thin sample. The scores barely move: $41.6B either way for permanent credits. To reverse, use `results/v0315_stage3/config_with_cutoff.R`.
2. **Three bug fixes on:** a repeated family choice, a child's own job offer, and tax liability counted once. Each has its own switch.
3. **Singles who share a tax return:** unchanged. Charging them the full contribution moves permanent credits from $41.24B to $42.35B.
4. **The refit**, which moves price sensitivity at ages 62-64 by 5.5% and little else.

## What went wrong overnight

- **My first choice on the 30% rule was wrong.** I dropped the limit entirely, committed that version and scored it. It let people with almost no income buy full-price plans. I replaced it after seeing its scores, which breaks the one-fit rule I had written down. `docs/prereg_v0315_refit.md` records it.
- **The ten-year run stopped in 2033.** Near a budget cliff the premium has no exact solution, and the fallback solver looped until it hit its limit. The accepted error is now a setting. The rerun uses 0.01% of the premium instead of 0.001%, and is checked against the years that had already solved. It then failed again in the employer-offer loop for the same reason, and needed a looser tolerance there too. 2032, solved both ways, differs by $0.0002B.
