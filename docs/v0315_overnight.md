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
| Stage 3: two bug fixes, 30% rule, refit, six policies, backcasts | Done twice. The second pass follows a review that found one fix was wrong. The candidate needs your approval | `docs/v0315_stage3.md` |
| Stage 4: ten-year baseline and permanent credits | Done. Insurance coverage matches CBO; cost is 42% higher ($462B against $326B, 2027-2035) | `docs/v0315_stage4.md` |
| Stage 4: the same with gradual employer response | Done. $442B, 35% above CBO, but employer coverage falls 1.5M a year against CBO's 3.5M | `docs/v0315_stage4.md` |
| Stage 5: ten-year public option | Exploratory only, no decision rules written. Saves $267B over 2028-2036, but moves 3.1M to 5.4M people out of employer coverage; RAND has 0.1M to 0.6M | `results/v0315_stage4/public_option_exploratory_2028_2036.csv` |
| Second-agent review of the stage 3 and 4 code | Done. Found the wrong fix and several errors in the write-ups, now corrected | |
| Tests | Fast suite passes. All 12 slow tests passed on the corrected code, before a last small cleanup that left the data and the credits score identical | |

A third review, after the 8 am pause, recommended approval with conditions. Its corrections are in the stage 3 and stage 4 write-ups.

## Decisions for you

All four were approved on December 23, 2026.

1. **Replace the 30%-of-income rule with "a plan must cost less than all of income."** The take-up data reject 30%, on a thin sample. They would reject 100% too; that limit is a safeguard against a flaw in the model. Permanent credits cost $41.3B under either rule. To reverse, use `results/v0315_stage3/config_with_cutoff.R`.
2. **Two bug fixes on:** a repeated family choice, and tax liability counted once. Each has its own switch.
3. **Singles who share a tax return:** unchanged. Charging them the full contribution moves permanent credits from $41.24B to $42.35B.
4. **The refit.** No parameter moves by more than 1.4%.

## What went wrong overnight

- **One bug fix was wrong.** I assumed that employer coverage with no head offer meant a child's own job. It is usually a spouse's, which is a real offer. The review caught it after I had scored everything. I turned it off, refit and reran. Permanent credits moved from $41.6B to $41.3B. This is a second change made after seeing scores.
- **My first choice on the 30% rule was wrong.** I dropped the limit entirely, committed that version and scored it. It let people with almost no income buy full-price plans. I replaced it after seeing its scores, which breaks the one-fit rule I had written down. `docs/prereg_v0315_refit.md` records it.
- **The ten-year run stopped in 2033.** Near a budget cliff the premium has no exact solution, and the fallback solver looped until it hit its limit. The accepted error is now a setting. The rerun uses 0.01% of the premium instead of 0.001%, and is checked against the years that had already solved. It then failed again in the employer-offer loop for the same reason, and needed a looser tolerance there too. 2032, solved both ways, differs by $0.0002B.
