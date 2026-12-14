# v0.2.1 cross-model scorecard: results

Status as of 2026-12-13, branch `main` (tag `v0.2.2`; v0.2.1 numerical results, with v0.2.2 removing legacy v0.1 presets, retired Calibration A config, and v0.1.10 scorecard rows with bit-identical live parameters). The headline PROMPT model is the locked literature calibration **L** (`choice_model/config/v02_literature.R`, β = 58.50, θ = 0). The CSVs hold L only (six rows). Calibration **A** (β = 25.01, θ = 0.025) was retired as of v0.2.1 because it shared the CBO-fitted θ and its config was removed in v0.2.2 (still archived at tag `v0.2.0`). MediKids has no published outside score and is omitted from the headline slide deck while kept in the full scorecard table below. No behavioral parameter was refit to outside scores, and no parameter is fit to a CBO score.

**What changed in v0.2.1** (`docs/prereg_v021_remove_cbo_fits.md`, `docs/v021_decisions.md`): the two CBO-fitted values were removed. `offer_temp_mult` went from 0.4 to the firm-size vector (0.411, 0.371, 0.338, 0.309) = 1 − exp(−(r + δ_s)T), with r = 0.122, δ_s from Census BDS firm death rates and T = 3. θ went from 0.025 to 0, the preregistered fallback, not a data-preferred value: the two moments cannot pin θ. The sum of squared z is 0.54 at θ = 0, 0.07 at θ = 0.25 (β 82.2) and 1.37 at θ = 1, all under 3.84, and at θ = 1 no β reaches the CommCare band. The moments mildly prefer θ near 0.25 but cannot exclude 0. θ = 0.25 would also raise the base claims ratio to 1.25, against CMS's 0.87 on PROMPT's basis. β was refit to 58.50 (was 58.09); CommCare sits at the −27% band edge, Tebaldi is −4.97%, and the AFG offer slopes are unchanged. R0 is 1.017 (was 1.047). A bridge run (θ = 0.025 with the new multiplier) moved only `eptc_temp`, and only slightly (offers lost −0.10M, ESI +0.11M, net +$0.01B), so θ = 0 drives most of the change. CBO-derived inputs that are not fits remain: base-file population reweighting, Marketplace level (`level = "cbo"`), Medicaid target 74.4M, and the P.L. 119-21 churn (10%), procedural share (70%) and `procedural_ratio` = 1 from CBO 61837.

Files:
- `policy_scores.csv`: one row per policy (L only).
- `policy_scores_ledger.csv`: every federal ledger line, with an `in_net` flag.
- `benchmarks.csv`: outside scores.

The rendered report is `prompt_v02_report.html`.

## Results

Units: coverage changes in millions of people; Bench. is the percent change in the benchmark premium; Net is the one-year federal cost in billions of 2026 dollars.

| Policy | Source | Insured | MKT | ESI | MCD | MCD, any source | Bench. | Net |
|---|---|---|---|---|---|---|---|---|
| Enhanced PTC, permanent | CBO / Urban | +3.4 / +4.9 | +6.9 / +7.3 | −3.5 / −3.2 | +0.5 / +0.4 | | −7.6 / −5.7 | 35.0 (10-yr avg) |
| | L | +3.16 | +9.86 | −7.34 | +0.55 | +0.17 | −3.8 | 50.0 |
| Enhanced PTC, through 2028 | CBO (2028) | +4.0 | +6.2 | −2.1 | +0.4 | | −9.0 | 27.6 |
| | L | +3.88 | +7.51 | −3.81 | +0.33 | +0.09 | −4.6 | 46.3 |
| P.L. 119-21, secs. 71119 + 71107 (not held out: uses CBO 61837 administrative-loss inputs) | CBO 61837, matched scope (2034) | −6.0 | | | | | | |
| | L | −5.27 | +0.05 | +0.10 | −5.75 | −5.60 | −0.1 | −57.0 |
| Public option (no employer access) | Envelope | +0.8 (0.3 to 1.8) | +0.6 | −0.3 | 0.0 | | −7.5 | |
| | L | +0.28 | +2.29 | −6.53 | +0.38 | +0.10 | −18.0* | −33.9 |
| Medicare buy-in, 55+ | Envelope | +0.6 (0.2 to 1.0) | −1.2 | −0.8 | 0.0 | | −2.0 | |
| | L | +1.02 | −1.37 | −0.35 | +0.02 | n/a | +0.0 | 9.9 |
| MediKids, 0 to 18 | Stylized envelope, no published score | +2.5 | −1.5 | −15.0 | +19.0 | | | |
| | L | +1.13 | −0.86 | +1.44 | +0.81 | +17.54 | +0.7 | 26.0 |

\* For the public option, Bench. is the private silver premium.

The headline columns use the ESI-priority count: a person with both ESI and Medicaid counts once, as ESI, so each row sums to zero. "MCD, any source" is CBO's convention, which counts that person in both. ESI is the same under both conventions.

### Temporary extension: employer-multiplier sensitivity (v0.2.1)

`eptc_temp` under v0.2.1 L, changing only the employer-offer multiplier (`eptc_temp_sensitivities_v021.csv`). Insured / ESI / net federal:

| Multiplier | Insured | ESI | Net fed. |
|---|---:|---:|---:|
| Headline, T = 3 (0.411, 0.371, 0.338, 0.309) | +3.88M | -3.81M | +$46.3B |
| T = 2 | +4.00M | -3.11M | +$45.3B |
| Discount rate only (0.306) | +3.96M | -3.30M | +$45.5B |
| Firm-weighted death rates | +3.85M | -4.01M | +$46.6B |
| m = 1 (reproduces the permanent row exactly) | +3.16M | -7.34M | +$50.0B |
| Offers frozen (diagnostic) | +4.31M | -0.97M | +$41.9B |

Reasonable multipliers keep the ESI loss between -3.1M and -4.0M, against CBO's -2.1M in 2028. The row inherits the permanent offer slope (about 2x CBO), so it is not an independent test of temporariness.

## Hits

- **Enhanced credits, insured:** L comes 0.24M below CBO on the permanent extension and 0.12M below on the temporary one. It insures more people under the temporary extension than the permanent one, as CBO does.
- **P.L. 119-21:** matched to the same two provisions, CBO estimates about −6.0M and the model gets −5.27M. The row is not held out, because it uses CBO 61837 inputs. The full-law −10.9M covers provisions the model does not score.
- **Medicare buy-in:** take-up is 2.77M, inside the 1.5M to 4.5M envelope. The insured gain (+1.02M) lands just above the +0.2M to +1.0M range, a narrow miss (v0.2.0: +0.99M, inside).
- **MediKids, Medicaid count:** counted CBO's way, Medicaid rises 17.5M, close to the envelope's +19M.

## Misses

- **The employer side responds too much.** Under the permanent extension, ESI falls about twice as much as in CBO and Urban; the offer module drops 4.79M policyholders' offers. Under the public option, ESI falls 6.53M, against less than 0.5M in the envelope.
- **Benchmark premiums fall too little** on enhanced credits: −3.8% (permanent) and −4.6% (temporary), against −5.7% to −9.0%.
- **The enhanced-credit Medicaid spillover** counted CBO's way is +0.17M, against CBO's +0.5M. It matches only under the ESI-priority count.
- **MediKids ESI** rises 1.44M instead of falling 15M. The model lets families add MediKids and keep the employer plan, so this is a behavioral gap, not a counting one.
- **2018 Arkansas work-requirement backcast:** `historical_tests.csv` shows PROMPT cuts 75.9% of targeted expansion adults aged 30 to 49 (51.0% under the CPS annual-work-pattern sensitivity) against Sommers et al. (~25%).
- **Claims level:** the base claims-to-premium ratio R0 is 1.017 against CMS PY2026 incurred/premium 0.842 (0.870 on PROMPT's basis, including net reinsurance). This is a known claims-level miss; θ is not used to absorb it.

## Checks

- Coverage conservation holds on every row (largest leftover 1.2e-12, computed from `policy_scores.csv`).
- The federal ledger lines that enter the net sum to net cost on every row (residual 0). The old CSV gap came from the Basic Health Program and Section 1332 lines (−$2.2B to +$0.4B) and the MediKids FMAP adjustment.
- The only NAs are on the Medicare buy-in rows: `offers_lost_m`, because offers are held fixed, and the any-source columns, because `mbi_coverage()` reports one convention.

## Flags

- **MediKids credit rule:** MediKids uses `credit = "enrolled_only"` (IRC 36B(c)(2)(D)) because `mk_family_alt` refuses `"bar"`. This changes what the row measures.
- **Public-option convergence:** the inner CSR loop hit its 60-iteration cap twice (largest gap 3.7e-5). The run took 1.4 hours. This is the least settled row.
- **Buy-in ledger:** `mbi_ledger()` has no BHP/1332 line, even with `ledger_bhp_1332 = TRUE`. This is flagged, not changed.
- **Timing and units:** CBO costs are ten-year averages in nominal dollars, and its coverage figures are for specific years. PROMPT is a one-year steady state in 2026 dollars.

## Next step (v0.3 priorities)

v0.2.1 is on branch `v0.2.1-remove-cbo-fits`, not yet merged or tagged. The first diagnostic for v0.3 is to decompose the enhanced-credit ESI loss into employer offer drops and voluntary switching, with no refit:
- **Enhanced credits:** rerun `eptc_perm` with `offers = list(mode = "none")`, under L (about 15 minutes of compute). The saved slim results in `choice_model/output/scorecard_v02/` (gitignored) already hold the dollar split.
- **Public option:** the same check would add about 3.5 hours. Do it only if the enhanced-credit result calls for it.
- Follow with voluntary Medicaid-to-ESI switching, year-one auto-renewal inertia, and true SIPP-imputed monthly hours volatility for work requirements.
