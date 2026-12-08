# Scenario grid: decisions (D28/D74, reported policy scores)

December 8, 2026. PROMPT v0.1.10 (`d72`). Finish line item 2. Registered before any grid run, with `docs/research/preregistrations/grid_expectations.md`.

## Arms (owner ruling, 2026-12-08: "Reset / halfway / ARPA")

Applicable percentages (share of income), by FPL. All arms are fixed in every year (no indexing), as ARPA/IRA's were; current law keeps its statutory indexing.

| FPL | Current law 2026 | Low (reset) | Medium (halfway) | High (ARPA/IRA) |
|---|---:|---:|---:|---:|
| below 133 | 2.10 | 2.00 | 1.00 | 0.00 |
| 133 | 3.14 | 3.00 | 1.50 | 0.00 |
| 150 | 4.19 | 4.00 | 2.00 | 0.00 |
| 200 | 6.60 | 6.30 | 4.15 | 2.00 |
| 250 | 8.44 | 8.05 | 6.025 | 4.00 |
| 300 | 9.96 | 9.50 | 7.75 | 6.00 |
| 400 | 9.96 | 9.50 | 9.00 | 8.50 |
| Income cap | 400% | 400% | 600% | none |

- **Low ("reset and freeze", percentages only):** the 2014 statutory percentages (26 USC 36B(b)(3)(A)(i)) with the index reset to 1 and frozen. Linear between points, as the model treats every schedule. A statutory reset would also move the employer affordability threshold (same adjustment, 9.96% to 9.50%); `score_policy()` cannot change it per scenario, so **low keeps affordability at 9.96%**. That understates low's firewall loosening and its employer exits slightly (session 15's indexing run moved both). The widening gap with current law on the path comes from freezing, not from resetting.
- **Medium:** the midpoint of low and high at each point, flat 9.00% from 400% to 600% FPL, no credit above 600%.
- **High:** exactly the model's `enhanced` schedule (ARPA/IRA). It is also the "full ARPA/IRA" arm of the finish line, so there are three arms, not four.
- **Unchanged in every arm:** the employer affordability threshold (9.96% in 2026, indexed; ARPA did not change it), the 100% FPL floor, the lawful-presence rules, premiums at 2026 levels before the premium loop, and every parameter.

## Runs

1. **Static 2026** (`choice_model/analysis/grid_static.R`): one `calibrate_baseline()` at current law; for each arm, `score_policy()` with `sched_scen` = the arm and the permanent offer response (`offers = list(mode = "perm")`, `offer_kappa`), premium loop solved.
2. **Path 2026-34**: `run_projection.R aligned 2026:2034 baseline,perm_offers,grid_low,grid_mid grid_d72`. Default alignment (CBO February 2026 projections, 62539, for Medicaid and marketplace). `perm_offers` is the high arm. New scenario names `grid_low` and `grid_mid` run the same offer response with their schedules. The default scenario list and every default output are unchanged.

## Reported outcomes

- **Static, total and by FPL band** (annual MAGI FPL: 0-138, 138-200, 200-400, 400-600, 600+; credit eligibility uses projected income, so bands are approximate for eligibility): change in insured, marketplace, Medicaid/CHIP, employer, outside-marketplace nongroup and uninsured (millions, `esi_priority` count, modeled population; held-constant persons do not move). Gross credit change (complete outlay including the SM alternatives and offer-dropped states, $B a year in 2026 dollars), total and by band.
- **Static, total:** benchmark premium change and the federal ledger's net cost: gross credit plus Medicaid/CHIP federal cost minus the employer-exclusion revenue gain. The ledger is accounting from Phase 4 (`R/18_ledger.R`); it is not tested against CBO.
- **Static net federal cost by band (apportioned, after review):** each band's gross credit change, plus the ledger's Medicaid line times the band's share of the Medicaid change, minus the exclusion line times the band's share of the employer loss. An apportionment, not a band-level ledger; it sums to the total.
- **Path, totals by year:** insured, marketplace, Medicaid, employer, benchmark, and gross credit change in nominal dollars, with 2026-34 sums. No net federal cost on the path (no ledger there) and no bands. This leaves a finish-line item (net federal cost on the path) open; the owner is asked to amend it or to authorize a path ledger.

## What is and is not claimed

These are model scores at 2026 inputs, not CBO replications. The high arm is the one comparable to CBO (61734); that comparison is finish line item 3. The scorecard's known weaknesses carry into the grid and are stated beside it: 400%+ entrants below CBO's (2.96M at `d72` against about 3.5M) with credits per entrant about 1.6x; the 61734 cost level 1.36x high at 2026 inputs; no P.L. 119-21 sec. 71302 and no tax ledger on the path. Ranges (item 4) come later; these are point estimates.

## Checks registered (pass or the run is not reported)

- The static high arm reproduces the `d72` static enhanced numbers (`docs/research/results/d72_member_joint_refit_results.md`): insured +3.39M, employer -3.50M, gross credit $48.6B, net federal $40.8B (to rounding). The script stops on a mismatch.
- `grid_schedules()$high` is identical to `applicable_pct_schedules()$enhanced` (unit test).
- Static band sums equal the totals (coverage to 1e-9M, credit to $1e-6B); the apportioned net by band sums to the ledger's net.
- Default gates (`GATE_SCOPE=current`) pass after the code change: `ident_d72` and `projid_d72` IDENTICAL.
