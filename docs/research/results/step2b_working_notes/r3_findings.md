# Step 2b R3 findings (Programmer; runs done, gates NOT run)

Runner: choice_model/analysis/run_step2b_oep_trim_decomp.R, 935 s, exit 0, all 9 arms converged.
Reproduction: A3 max |diff| vs Step 2 scorecard 3.6e-12, A4 4.5e-13 (all perm columns). PASS.
Curated CSVs (results/step2b_oep_trim_decomp_2026-12/): step2b_scorecard.csv, step2b_gap_table.csv, step2b_holders_by_band.csv,
step2b_shifters_by_cell.csv, step2b_reads_misc.csv, plus R2's r1_label_diff.csv, cms_income_targets_by_variant.csv,
base_variants_marketplace_summary.csv. Gitignored extras: choice_model/output/step2b_extract_*.rds, step2b_holders_by_coworker_cell.csv.

## Gap table (later arm minus earlier arm; M persons, $B)
| Pair | Offers lost | 400%+ | <400% | dESI | dMKT | dUN | dPTC | stayer part | mass part | net fed |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A3 -> A4 | +1.267 | +0.726 | +0.709 | -1.362 | +1.436 | -0.179 | +8.19 | +1.22 | +6.97 | +5.11 |
| D1 -> D2 (kappa 0) | 0 | +0.308 | +0.390 | -0.184 | +0.698 | -0.497 | +3.66 | +0.55 | +3.11 | +3.28 |
| D3 -> D4 (annual cells) | +1.273 | +0.756 | +0.595 | -1.428 | +1.351 | -0.085 | +5.61 | -0.24 | +5.85 | +2.16 |
| A3 -> D5a (Step B only) | +1.227 | +0.695 | +0.710 | -1.315 | +1.405 | -0.194 | +8.10 | +1.22 | +6.88 | +5.15 |
| A3 -> D5b (Step A only) | +0.004 | +0.003 | +0.007 | +0.005 | +0.010 | +0.009 | +0.36 | +0.17 | +0.19 | +0.35 |
| A3 -> A4p (150_250) | +0.475 | +0.283 | +0.403 | -0.645 | +0.686 | -0.145 | +4.03 | +0.67 | +3.36 | +2.67 |
Shares of A3->A4 (offers / 400%+ / dPTC): D1->D2 0 / 42% / 45%; D3->D4 100% / 104% / 69%; D5a 97% / 96% / 99%; D5b 0.3% / 0.4% / 4%; A4p 37.5% / 39% / 49%.
Levels: A4p offers lost 3.20M, 400%+ 2.85M, <400% 4.04M, dPTC $50.53B. D1 dPTC $38.38B, D2 $42.04B.

## Main surprise: cell reassignment explains none of the offer gap
With cells_on_proj_income = FALSE the offers gap is unchanged (+1.273M vs +1.267M) and the 400%+ gap is slightly larger.
Why (from the reads): the MKT shifters rise in almost every cell in BOTH comparisons, by similar dollar amounts (2019 form, $/yr):
- A3->A4 families: f_138_250 +$710 to +$840; f_250_400 +$1,090 to +$1,230; f_gt400 +$1,700 to +$2,060; family "all" cell +$1,900.
  Singles: f_100_138 FALL -$530 to -$1,850; f_138_250 +$330 to +$675; f_250_400 +$620 to +$1,045; f_gt400 +$540 to +$1,100.
- D3->D4 (annual cells): families f_138_250 +$850 to +$920; f_250_400 +$1,250 to +$1,640; f_gt400 +$1,560 to +$2,300. Singles +$50 to +$1,010.
Reading: the trim raises each enrollee's projected income, so their current-law credits fall and calibration must raise the MKT shifter
to rationalize the same observed marketplace choices, whatever the cell definition. The shifter channel works through the credit level,
not through cell reassignment. So D3/D4 does not isolate the shifter channel (prereg 5.6 predicted +0.15-0.40M residual; got +1.27M: miss).
Holder mean |dWbar| ($, wtp_w-weighted): A3 420 -> A4 630 (+50%), D3 468 -> D4 680, A4p 500. The rise is uniform across annual FPL bands
(<138%: 457 -> 645; 400%+: 415 -> 629) and across holders with and without a marketplace member in the HIU. Prereg 5.3 said +25-40%: miss (above).
Offers lost rise in every annual band, about +40-48% each; most in absolute terms at 400%+ (1.50 -> 2.22M) because most holders are there (60.6 of 102.0M).

## Other reads
- Step B (income map) carries essentially all of it (D5a 96-99%); Step A composition ~0 (D5b; 0.36B dPTC). Prereg 5.7: HIT.
- Mixed households: holders whose HIU has non-NA fpl_proj_mkt = 2.06M of 102.0M (2.0%); their offers lost rise 0.072 -> 0.105M; single holders
  with own fpl_proj_mkt 1.19M. Prereg 5.4 (1-3%): HIT. Channel 3 is small (~0.03M of offers gap), but their dWbar rises like everyone else's.
- off_dominance: singles observed OFF relabeled MKT 0.069M (A3) -> 0.058M (A4); families with OFF blocked & obs OFF 0.074M -> 0.041M.
  Channel 5 is tiny and moves the other way (fewer relabels on v5). Lead's 10% offers share: miss (≈0, opposite sign).
- p4 two-way offer gains are 0 in every arm (dW < 0 everywhere under ePTC, so no cell gains). Not new, but worth a line.
- R0 / CSR load: A3 1.0437 / 0.315, A4 1.0265 / 0.284; D5a 1.0276 / 0.285; A4p 1.0305 / 0.288. dphi barely moves (-4.69 vs -4.63%).
- kappa = 0 (D1/D2): offers 0 (check passes). Remaining gap: 400%+ +0.308M (prereg 0.05-0.20, and the stated surprise was ">0.3M": just over),
  dESI -0.18M (prereg -0.05 to -0.15: slight miss), dPTC +$3.66B (prereg 1.5-3.5: slight miss above). Without offers the trim still
  adds 0.70M entrants and cuts dUN by 0.50M more: direct entry is bigger than the 15% / 10% the prereg gave it.
- Stayer windfall (descriptive split, per unit: min(m0, m1) x change in credit per unit of MKT mass): A3->A4 stayer part +$1.22B (15% of $8.19B),
  kappa-0 pair +$0.55B. Prereg channel 2: $2.3B (1.5-3.2): MISS, below range, IF this split is accepted as the windfall measure. Caveat: the split
  is mine, not pre-registered; with probability-weighted mass it attributes price effects on partial stayers by min(m0, m1).
- A4p (150_250): offers +0.475M (prereg 0.05-0.35: miss), 400%+ +0.283M (0-0.15: miss), dPTC +$4.03B (1.5-3.0: miss). Not the ">half of offers"
  surprise (37.5%). Same mechanism: moving 100-150% mass into 150-250% still lowers those enrollees' current-law credits, raising 138-250 shifters
  (+$600-$920) and holders' dWbar (+19%).

## Implication for D70 (for Conductor/Reviewer, not my call)
Every OEP trim variant raises offer drops roughly in proportion to how much it raises enrollees' projected income, because kappa was fitted with
shifters calibrated on untrimmed v4 income. The trim and kappa are not separable: any trim implies a kappa refit question.

## Files changed/created (for your commit; I commit nothing)
- M base_file/R/11_marketplace_adjust.R (oep_trim_realloc; default branch untouched, verified identical rebuild of v5)
- M choice_model/ops/run_gates.sh (adds test_oep_trim_realloc)
- A choice_model/tests/test_oep_trim_realloc.R
- A choice_model/analysis/step2b_build_bases.R
- A choice_model/analysis/run_step2b_oep_trim_decomp.R
- A results/step2b_oep_trim_decomp_2026-12/*.csv (8 files)
Gates not run (as instructed). Full gates under UTF-8 ~45 min when you say go.
