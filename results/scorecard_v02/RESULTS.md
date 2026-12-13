# v0.2 cross-model scorecard: results

Status as of 2026-12-13, branch `main` (tag `v0.2.0`). The headline PROMPT model is the locked literature calibration **L** (`choice_model/config/v02_literature.R`, β = 58.09). An optional 2026-anchored sensitivity (**A**, `choice_model/config/v02_anchored_2026.R`, β = 25.01) is retained in the CSVs below for reference (12 rows across six policies). MediKids has no published outside score and is omitted from the headline slide deck while kept in the full scorecard table below. No behavioral parameter was refit to outside scores.

Files:
- `policy_scores.csv`: one row per policy and calibration.
- `policy_scores_ledger.csv`: every federal ledger line, with an `in_net` flag.
- `benchmarks.csv`: outside scores.

The rendered report is `prompt_v02_report.html`.

## Results

Units: coverage changes in millions of people; Bench. is the percent change in the benchmark premium; Net is the one-year federal cost in billions of 2026 dollars.

| Policy | Source | Insured | MKT | ESI | MCD | MCD, any source | Bench. | Net |
|---|---|---|---|---|---|---|---|---|
| Enhanced PTC, permanent | CBO / Urban | +3.4 / +4.9 | +6.9 / +7.3 | −3.5 / −3.2 | +0.5 / +0.4 | | −7.6 / −5.7 | 35.0 (10-yr avg) |
| | L / A | +3.21 / +1.60 | +9.87 / +6.99 | −7.30 / −5.60 | +0.54 / +0.41 | +0.17 / +0.12 | −4.0 / −3.2 | 49.7 / 39.8 |
| Enhanced PTC, through 2028 | CBO (2028) | +4.0 | +6.2 | −2.1 | +0.4 | | −9.0 | 27.6 |
| | L / A | +3.91 / +2.37 | +7.61 / +5.36 | −3.92 / −2.91 | +0.33 / +0.26 | +0.09 / +0.07 | −5.1 / −3.7 | 45.3 / 36.8 |
| P.L. 119-21, secs. 71119 + 71107 | CBO 61837, matched scope (2034) | −6.0 | | | | | | |
| | L / A | −5.26 / −5.20 | +0.05 / +0.04 | +0.11 / +0.21 | −5.75 / −5.77 | −5.60 / −5.62 | −0.1 / −0.2 | −57.0 / −57.2 |
| Public option (no employer access) | Envelope | +0.8 (0.3 to 1.8) | +0.6 | −0.3 | 0.0 | | −7.5 | |
| | L / A | +0.26 / +0.07 | +2.23 / +2.12 | −6.44 / −4.69 | +0.37 / +0.26 | +0.09 / +0.06 | −18.1 / −13.0* | −34.2 / −24.6 |
| Medicare buy-in, 55+ | Envelope | +0.6 (0.2 to 1.0) | −1.2 | −0.8 | 0.0 | | −2.0 | |
| | L / A | +0.99 / +0.91 | −1.32 / −1.11 | −0.35 / −0.24 | +0.02 / +0.01 | n/a | −0.3 / −0.9 | 9.4 / 7.9 |
| MediKids, 0 to 18 | Stylized envelope, no published score | +2.5 | −1.5 | −15.0 | +19.0 | | | |
| | L / A | +1.16 / +1.03 | −0.87 / −1.03 | +1.40 / +1.31 | +0.89 / +1.04 | +17.64 / +20.30 | +0.8 / +1.0 | 26.4 / 29.6 |

\* For the public option, Bench. is the private silver premium.

The headline columns use the ESI-priority count: a person with both ESI and Medicaid counts once, as ESI, so each row sums to zero. "MCD, any source" is CBO's convention, which counts that person in both. ESI is the same under both conventions.

## Hits

- **Enhanced credits, insured:** L comes within 0.2M of CBO on both the permanent and the temporary extension. On the temporary extension, L and A bracket CBO's Marketplace gain. Both calibrations insure more people under the temporary extension than the permanent one, as CBO does.
- **P.L. 119-21:** matched to the same two provisions, CBO estimates about −6.0M and the model gets −5.2M to −5.3M. The full-law −10.9M covers provisions the model does not score.
- **Medicare buy-in:** take-up is 2.25M to 2.68M, inside the 1.5M to 4.5M envelope.
- **MediKids, Medicaid count:** counted CBO's way, Medicaid rises 17.6M to 20.3M, which brackets the envelope's +19M.

## Misses

- **The employer side responds too much.** Under the permanent extension, ESI falls about twice as much as in CBO and Urban; the offer module drops 3.9M to 4.8M policyholders' offers. Under the public option, ESI falls 4.7M to 6.4M, against less than 0.5M in the envelope.
- **Benchmark premiums fall too little** on enhanced credits: −3% to −5%, against −5.7% to −9.0%.
- **The enhanced-credit Medicaid spillover** counted CBO's way is +0.1M to +0.2M, against CBO's +0.5M. It matches only under the ESI-priority count.
- **MediKids ESI** rises 1.3M to 1.4M instead of falling 15M. The model lets families add MediKids and keep the employer plan, so this is a behavioral gap, not a counting one.
- **2018 Arkansas work-requirement backcast:** `historical_tests.csv` shows PROMPT cuts 75.8% of targeted expansion adults aged 30 to 49 (51.1% under the CPS annual-work-pattern sensitivity) against Sommers et al. (~25%).

## Checks

- Coverage conservation holds on every row (largest leftover 1.1e-12).
- The federal ledger lines that enter the net sum to net cost on every row (residual 0). The old CSV gap came from the Basic Health Program and Section 1332 lines (−$2.2B to +$0.4B) and the MediKids FMAP adjustment.
- The fast test suite passes.
- The only NAs are on the Medicare buy-in rows: `offers_lost_m`, because offers are held fixed, and the any-source columns, because `mbi_coverage()` reports one convention.

## Flags

- **MediKids credit rule:** MediKids uses `credit = "enrolled_only"` (IRC 36B(c)(2)(D)) because `mk_family_alt` refuses `"bar"`. This changes what the row measures.
- **Public-option convergence:** the inner CSR loop hit its 60-iteration cap 5 times under L and 6 times under A (largest gap 1.7e-4). The runs took 2.0 and 1.4 hours. This is the least settled row.
- **Buy-in ledger:** `mbi_ledger()` has no BHP/1332 line, even with `ledger_bhp_1332 = TRUE`. This is flagged, not changed.
- **Timing and units:** CBO costs are ten-year averages in nominal dollars, and its coverage figures are for specific years. PROMPT is a one-year steady state in 2026 dollars.

## Next step (v0.3 priorities)

`v0.2.0` is locked and tagged on `main`. The first diagnostic for v0.3 is to decompose the enhanced-credit ESI loss into employer offer drops and voluntary switching, with no refit:
- **Enhanced credits:** rerun `eptc_perm` with `offers = list(mode = "none")`, under L (about 15 minutes of compute). The saved slim results in `choice_model/output/scorecard_v02/` (gitignored) already hold the dollar split.
- **Public option:** the same check would add about 3.5 hours. Do it only if the enhanced-credit result calls for it.
- Follow with voluntary Medicaid-to-ESI switching, year-one auto-renewal inertia, and true SIPP-imputed monthly hours volatility for work requirements.
