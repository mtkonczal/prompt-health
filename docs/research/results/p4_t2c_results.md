# Phase 4 T2c results: coworker mixing (offer_mix) with T2a pass-through ON, flat contributions

Run 2026-11-29 on branch p4-t2c, Session 14 config, base file v4, one R process at a time, thread-pinned. Expectations: `p4_t2c_expectations.md` (committed before any code, with a dated addendum after the Opus review and before any firm_avg or size_state run); decisions and the reviewer log: `p4_t2c_decisions.md`. Switch `offer_mix` (default `own_cell` = the previous behavior). Every run has `esi_passthrough = TRUE` and flat contributions; the reference is the T2a ON run (`p4_t2a_results.md`). kappa is NOT refit (D28): 2.45e-4 (60437) and 9.75e-5 (S.3385) are the own_cell values.

Gates (all run on this branch, all pass): `test_offer_mix` (new), `check_defaults_identity` new and legacy (vs aa74f84) IDENTICAL, `check_projection_identity` PROJECTION IDENTICAL, test_params, test_esi_contrib, test_esi_passthrough, test_scenario_state, test_switches, test_hom_key, test_homogeneity. The own_cell scenario runs reproduce the committed T2a-ON numbers exactly (R0, employer, marketplace, offers lost, cost, entrants, 58313: same to all printed digits).
Reviewer verdict (Opus 5.5, t40): APPROVE WITH CHANGES on the code and design (bit-identity low risk, firm_avg faithful to [R2], no own-credit tie in the drop rule); its direction logic for offers lost turned out wrong, see below.

## Headline: offers lost go UP, not down
| 60437, T2a ON | own_cell | firm_avg | size_state |
|---|---|---|---|
| offers lost (M) | 2.142 | 2.658 | 2.916 |
| employer (M) | -2.99 | -3.50 | -3.71 |
| marketplace (M) | +6.20 | +6.35 | +6.39 |
| Medicaid (M) | +0.47 | +0.49 | +0.49 |
| outside (M) | -0.19 | -0.17 | -0.14 |
| insured (M) | +3.49 | +3.17 | +3.04 |
| premiums | -5.07% | -4.54% | -4.55% |
| R0 | 1.0347 | 1.0347 | 1.0347 |
| entrants (M) | 6.21 | 6.36 | 6.40 |
| entrants above 400% FPL (M) | 1.98 | 2.09 | 2.11 |
| of which offer-loss entrants above 400% (M) | 0.34 | 0.46 | 0.48 |
| entrants below 400% (M) | 4.23 | 4.27 | 4.29 |
| above-400 share of entrants | 31.8% | 32.9% | 32.9% |
| cost total ($B/yr) | 46.5 | 48.3 | 48.3 |
| cost above / below 400% FPL ($B) | 11.7 / 34.8 | 12.5 / 35.8 | 12.4 / 36.0 |
| avg new credit ($) | 6,514 | 6,538 | 6,499 |
| S.3385 offers lost (M) | 0.849 | 1.064 | 1.165 |
| S.3385 employer (M) | -1.91 | -2.12 | -2.20 |
| S.3385 insured (M) | +4.07 | +3.94 | +3.89 |
| 58313 offers lost (M) | 0.043 | 0.006 | 0.000 |
| 58313 nongroup / uninsured (M) | +1.11 / -0.84 | +1.10 / -0.85 | +1.10 / -0.85 |
| 58313 employer / Medicaid (M) | -0.75 / +0.48 | -0.72 / +0.48 | -0.72 / +0.48 |
| 58313 PTC outlay change ($B) | 10.32 | 10.34 | 10.34 |
Cells: own_cell 183 cells, firm_avg 81, size_state 7 (weighted holder shares by cell level and P0 clamp in the run logs; P0 is clamped for at most 0.2% of holders).

## Against the pre-registered expectations
Matched: R0 unchanged; 58313 nongroup, uninsured, employer, Medicaid each within 0.03M and cost within 0.2% of the reference; Medicaid within 0.1M; the fall in below-400 entrants was NOT matched (see below).
Did NOT match (the flagged surprises):
- **60437 offers lost UP +24% (firm_avg) and +36% (size_state)**, predicted DOWN 15-45% (about 80% confidence after the review). The expectations flagged "offers lost UP by more than 10%" as a surprise. size_state is NOT between own_cell and firm_avg-or-lower; more mixing raised drops further (also a listed surprise).
- Entrants above 400% FPL UP (1.98M to 2.09M / 2.11M), the above-400 share barely moved (31.8% to 32.9%); mix not corrected toward CBO's 3.4M / 3.5M. Below-400 entrants UP, not down. Cost UP +3.9% rather than DOWN.
- Insured gain falls (+3.49M to +3.17M / +3.04M), employer loss grows (-2.99M to -3.50M / -3.71M). Since the offers-lost increase is large, the T2a-ON employer shortfall against CBO (-3.50M) is closed under firm_avg with kappa fixed (-3.496M; S.3385 -2.12M vs -2.10M; insured +3.17M vs CBO +3.41M, S.3385 insured +3.94M vs +4.04M). That is a result of the structure change at fixed kappa, reported here and not used to tune anything.
- 58313 offers lost collapse (0.043M to 0.006M and 0.000M) but the 58313 coverage effects barely move.

## Why: the channels (offline decomposition, `analysis/p4_t2c_channels.R`, stored own_cell holder table; no scenario run)
Offers lost under own_cell reproduced exactly (2.142M). Switching one channel at a time (d = max(0, 1 - P1/P0), kappa fixed):
| | 60437 offers lost (M) |
|---|---|
| own_cell | 2.142 |
| firm_avg: dW pooled, P0 kept at own_cell | 2.352 (+0.21) |
| firm_avg: P0 pooled, dW kept at own_cell | 2.597 (+0.46) |
| firm_avg: both | 2.674 (the full run gives 2.658; dW differs slightly under the new premium path) |
| size_state both | 2.936 (full run 2.916) |
| firm_avg, headcount weights instead of wtp_w | 2.628 |
| firm_avg without the max(0, .) clamp | 2.674 (the clamp does nothing) |
By own wage band (offers lost, M, own_cell to firm_avg): under $30k 0.63 to 0.56; $30-70k 0.84 to 1.01; $70k+ 0.67 to 1.10. Mean base offer rate P0: under $30k 0.49 (own) vs 0.68 (pooled); $30-70k 0.77 vs 0.75; $70k+ 0.89 vs 0.79. Mean dW per holder by band (T2a ON, own_cell): -339, -356, -426 dollars: the HIGH-wage holders have the largest negative dW, not the smallest.
Reading: my pre-registered DOWN channels rested on the premise that high earners have small |dW| (weight tilt) and on the clamp. Neither holds: (i) high-wage holders under the enhanced credits (T2a ON) have the largest |dW|, so the weight tilt toward high earners does not shrink the pooled dWbar; (ii) the clamp channel is null; (iii) the P0 channel runs the OTHER way from my reading: pooling lowers P0 for the large high-wage group from 0.89 to 0.79, so (1 - P0) rises and its drop rate with it (the "UP channel" I rated as unlikely dominates), while the low-wage group's P0 rises from 0.49 to 0.68 but that group is smaller; (iv) averaging dW also raises drops (+0.21M) because the mid- and high-wage cells now carry the low-wage workers' large negative dW. The reviewer's channel logic had the same error. The own_cell mix is the one calibrated (kappa); the other mixes are not.

## Flags
- kappa was calibrated under own_cell; the firm_avg and size_state employer changes (-3.50M, -3.71M) land near or past CBO's -3.50M only because the structure change adds drops at the fixed kappa; this is not a calibration and should not be read as validation. A kappa refit under firm_avg would change this (an owner-level decision; not done, D28).
- `firm_avg_p0own` (P0 kept by wage band, dW pooled; the reviewer's split) is not built; the offline decomposition above gives its offers lost (2.352M) with the own_cell dW.
- The 58313 offers-lost collapse under firm_avg and size_state means the 58313 offer-response channel is switched off in practice (cells' dWbar there is about zero or positive), which is a change in the held-out diagnostic's mechanism even though its coverage numbers hold.
- dWbar averages over modeled offer holders only (held-constant and non-holder coworkers excluded); Wisconsin is in the non-expansion group by the hardcoded 2026 list.
- The own_cell run files overwrite the committed T2a-ON anchors CSV with the same numbers plus an `offer_mix` column and a different `seconds`.
