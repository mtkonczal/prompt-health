# v0.2.5 cross-model scorecard: results

Status as of 2026-12-15, `main` (tag `v0.2.5`). The headline model is the locked literature calibration **L** (`choice_model/config/v02_literature.R`, SHA-256 `23ddb0d5…`). Planning and decision records: `docs/prereg_v025_age_beta.md` (preregistration), `docs/v025_decisions.md` (decisions W1 to W20) and `docs/research/age_beta_consensus/` (referee record). v0.2.4 results stay in `results/scorecard_v02/` as the graded record.

## What changed in v0.2.5

v0.2.5 fixes two defects in how v0.2 used the literature.

1. **Literature shocks were applied in nominal 2026 dollars.** Tebaldi's +$120/yr is in 2014 to 2017 dollars ($165.56 in 2026 CPI-U). CommCare's $39/month is in 2011 dollars ($688/yr in 2026). PROMPT's response moves with β at an elasticity of only about 0.45, because shifters recalibrate at every β. So understating the shocks by about a third roughly doubled β. On its own, this correction takes a scalar β from 58.50 to 28.67. Once both shocks are deflated, CommCare and Tebaldi agree at about the same β. The v0.2.4 calibration sat at a corner of the CommCare band; that corner was an artifact of the dollar error.
2. **A single logit scale cannot reproduce Tebaldi's age gradient.** Tebaldi (2025, RES 92, pp. 598 to 599) estimates a separate premium coefficient in each of seven age bins. With one β, PROMPT's young-to-old response ratio is 1.4 to 1.65, against his 2.00, at any β and under any sample definition. The scalar was HISIM2 structure that v0.2 never revisited. v0.2.5 replaces it with a continuous piecewise-linear β(age) through knots at Tebaldi's bin midpoints. Tebaldi is matched on his own universe: subsidized adults aged 26 to 64 at 138 to 400% FPL, in units with no dependents.

| | v0.2.4 | v0.2.5 |
|---|---|---|
| Logit scale | β = 58.50 | β(age) at ages 28.5, 34.5, 40.5, 46.5, 52.5, 58.5, 63 = 35.49, 35.09, 36.31, 28.96, 31.69, 25.69, 25.87 |
| Tebaldi bins (7, % change for +$120 in 2014 to 2017 dollars) | 5 bins, all outside SEs; ratio 1.42 | all 7 within 0.004 pp; ratio 2.02 (target 2.00) |
| CommCare (SE 7.45 pp) | −27.0 (band edge, in nominal dollars) | −27.8 against −25.5 (z −0.31) |
| AFG offer slopes (×10⁻⁴) | 7.97 / 6.13 / 4.75 | 7.94 / 6.24 / 4.83 (refit; all three targets exact) |
| Shifter age cells | CBO's ≤30, 31–50, 51+ | Tebaldi's edges, with thin cells pooling to the adjacent age band |

**Also in v0.2.5.**
- A family-scale bug was caught and fixed before any result was used (W5).
- Code-review guards were added (W14).
- An audit of v0.1/CBO holdovers led to removals (W15):
  - the transition-layer λ, which had been fit to CBO's S.3385 path;
  - the Calibration A β search and the β-override arms, which fit or overrode β against a held-out backcast;
  - d72 test pins and dead scripts.

All of these were output-neutral under L. With the new switches off, the code reproduced the v0.2.4 fixture exactly. The v0.2.5 fixture was written under W16.

## Tier 2: real-world backcasts (`results/validation_v2/tier2_real_world_scorecard_v025.csv`)

These backcasts were seen under v0.2.0 to v0.2.4, so the v0.2.5 values are reruns after a revision, not blind tests. The revision was triggered by a Tier 1 literature miss, and the expected direction of each row below was recorded before the run (`docs/prereg_v025_age_beta.md`; `docs/research/age_beta_consensus/peer_step1.md`).

| Test | v0.2.4 | v0.2.5 | Reference / band | Preregistered direction |
|---|---:|---:|---|---|
| 2025→26 individual market (KFF June to June) | −26.2% (fail) | **−20.3% (pass, post-revision)** | −18%; band −22 to −10 | contraction shrinks ✓ |
| 2025→26 Marketplace >400% FPL | −30.0% (fail) | −23.9% (fail, post-revision) | −34.7%; band −35 to −55 | moves further outside ✓ |
| 2018 silver loading, Marketplace 250–400% FPL growth | +49.8% (fail) | +37.8% (fail, post-revision) | band +8 to +14 | not stated |

## Policy scores (`policy_scores.csv`)

Units: coverage changes in millions of people. Bench. is the percent change in the benchmark premium. Net is the one-year federal cost in billions of 2026 dollars. Outside scores are as in `results/scorecard_v02/benchmarks.csv`. The † marks a figure derived from published numbers.

| Policy | Source | Insured | MKT | ESI | MCD | MCD, any source | Bench. | Net |
|---|---|---|---|---|---|---|---|---|
| Enhanced PTC, permanent | CBO / Urban | +3.4 / +4.9 | +6.9 / +7.3 | −3.5 / −3.2 | +0.5 / +0.4 | | −7.6 / −5.7† | 35.0† (10-yr avg) |
| | v0.2.4 | +3.16 | +9.86 | −7.34 | +0.55 | +0.17 | −3.8 | 50.0 |
| | **v0.2.5** | **+2.07** | **+7.93** | **−6.29** | **+0.49** | **+0.19** | **−3.6** | **42.6** |
| Enhanced PTC, through 2028 | CBO (2028) | +4.0 | +6.2 | −2.1 | +0.4 | | −9.0 | 27.6† (3-yr avg) |
| | v0.2.4 | +3.88 | +7.51 | −3.81 | +0.33 | +0.09 | −4.6 | 46.3 |
| | **v0.2.5** | **+2.89** | **+6.04** | **−3.18** | **+0.28** | **+0.10** | **−3.9** | **39.9** |
| P.L. 119-21, secs. 71119 + 71107 (not held out: uses CBO 61837 inputs) | CBO 61837, matched scope | −6.0† | | | | | | |
| | **v0.2.5** | **−5.39** | +0.03 | +0.40 | −5.95 | −5.74 | −0.0 | −57.7 |
| Public option (no employer access) | Urban 2020 / RAND RR-3153 | +0.16 to +1.2 | | | | | −13 to −28 | −7.3 to −24 |
| | v0.2.4 | +0.28 | +2.29 | −6.53 | +0.38 | +0.10 | −18.0* | −33.9 |
| | **v0.2.5** | **+0.03** | **+2.19** | **−5.00** | **+0.25** | **+0.08** | **−14.4*** | **−27.0** |
| Medicare buy-in, 55+ (`ma_integrated`, offers on) | Urban 103577 (50–64, reported). Graded: take-up 1.5M to 5.0M | +0.07 | | | | | | |
| | v0.2.4 | +0.54 (take-up 2.94) | −0.85 | −1.57 | +0.07 | | +2.3 | n/a** |
| | **v0.2.5** | **+0.43 (take-up 2.45)** | **−0.74** | **−1.41** | **+0.07** | | **+2.0** | **n/a**** |
| MediKids, 0 to 18 (no outside score; not graded) | | | | | | | | |
| | **v0.2.5** | **+1.10** | −0.94 | +1.18 | +1.16 | +16.93 | +1.0 | 26.2 |

\* For the public option, Bench. is the private silver premium. \*\* Buy-in net federal cost is `NA` with offers on (PTC `+$8.61B`). `mbi_ledger()` does not yet split offer drops from voluntary exits.

**Reading the policy rows.** A real-dollar β of about half the old value shrinks every behavioral response.
- **Moves toward CBO:** the employer-coverage loss, the Marketplace surge and net federal cost.
- **Moves away from CBO:** the insured gain on enhanced credits (+2.07M vs. +3.4M; +2.89M vs. +4.0M). In v0.2.4, net insured looked close to CBO only because two roughly 2x errors offset: Marketplace was too high and ESI was too low. With both reduced, the remaining ESI over-response (−6.29M vs. −3.5M) no longer has a matching Marketplace overshoot to hide behind, and the insured gain falls short.
- **The public option** now lands below the Urban/RAND insured range (+0.03M).

## Historical tests (`historical_tests.csv`) and 2027 forecast

| Test | v0.2.4 | v0.2.5 | Comparator |
|---|---:|---:|---|
| Arkansas 2018, share of targeted adults 30–49 losing Medicaid | 75.9% | 76.2% | Sommers et al. ~25% |
| National work requirements, insured | −5.04M | −5.19M | CBO −5.3M; Urban −3.0 to −7.0M |
| 2023 family glitch fix: insured / nongroup / ESI | +0.33 / +0.37 / −0.09 | +0.31 / +0.44 / −0.22 | CBO 58313 +0.4 / +0.9 / −0.6 (not fully held out: `fam_segment` was adopted against this margin) |

2027 re-forecast (ungraded; `results/validation_v2/prospective_2027_v025_ungraded.csv`):
- Marketplace 14.74M; Marketplace plus off-exchange 17.44M.
- Medicaid work-requirement adult losses: Iowa −41.3%, Montana −34.7%, Nebraska −33.2%.

The D81 forecasts frozen on Dec 11 remain the graded record. Whether 2027 open-enrollment snapshots were public when this forecast was made was not checked.

## By construction (Tier 1 inputs, not tests)

All seven Tebaldi age bins, CommCare within its SE, and the three AFG offer elasticities.

## Hits

- **2025→26 expiration, individual market (pass, post-revision):** −20.3% against KFF's −18%, inside the −22 to −10 band. This is a rerun after a revision, not a blind test: the backcast was seen under v0.2.0 to v0.2.4. The revision was triggered by a Tier 1 miss, and its direction was preregistered.
- **Medicare buy-in take-up:** 2.45M, inside the preregistered 1.5M to 5.0M band. The v0.2.4 grade (2.94M) stays the graded record; this is a rerun.
- **Worker ESI take-up (offers fixed), held out:** −0.065, inside the −0.10 to −0.03 band.
- **Child Medicaid/CHIP crowd-out, held out:** 0.55, at the upper edge of the 0.25 to 0.55 band.

## Misses

- **The employer side still over-responds.** ESI falls −6.29M on permanent enhanced credits against CBO −3.5M. The ratio is now about 1.8x, down from 2.1x.
- **Enhanced-credit insured gains are now too small:** +2.07M against CBO +3.4M, and +2.89M against +4.0M. This is the flip side of the point above.
- **High-income response is too weak.** The >400% FPL expiration row is −23.9% against −35 to −55. Log utility's 1/c term makes price sensitivity fall steeply with income. Tebaldi's online appendix (Tables S2/S3) reports an income slope in the premium coefficient that is small and whose sign varies across age bins and years. This is the v0.3 target.
- **The Medicare buy-in still draws more from ESI (−1.41M) than from the Marketplace (−0.74M)**, while Urban draws mostly from the Marketplace. Its cost is also too high. PTC rises +$8.61B before the ESI tax-exclusion offset, which is not yet computed with offers on, against Urban's +$95M net federal change.
- **Within-Marketplace substitution is too weak (held out: Tebaldi Table 3 row 4).** A 1% increase in the Silver premium paid lowers Silver enrollment by 0.6% to 1.6% in PROMPT, against Tebaldi's 1.5% to 2.5%. That is 41% to 75% of Tebaldi's response by age bin, about half on average; the young/old ratio is 2.01 against his 1.47. Nest μ = 0.5 is the likely driver. This row cannot be used to fit μ without spending the test.
- **The public option insured effect (+0.03M) is now below the Urban/RAND range.**
- **Silver loading** overshoots by about 3x (+37.8% vs. +8 to +14%).
- **Arkansas work requirements:** 76% against about 25%.
- **Benchmark premiums still fall too little** on enhanced credits (−3.6% and −3.9% vs. −5.7% to −9.0%).
- **Claims level:** R0 is 1.022 against CMS's 0.842 (0.870 on PROMPT's basis).

## Preregistered held-out checks (`results/validation_v2/v025_fit/heldout/`)

| Age bin | 26–31 | 32–37 | 38–43 | 44–49 | 50–55 | 56–61 | 62–64 |
|---|---:|---:|---:|---:|---:|---:|---:|
| Tebaldi row 4: % change in Silver enrollment, +1% Silver premium | −2.36 | −2.48 | −2.11 | −2.27 | −1.89 | −1.73 | −1.49 |
| PROMPT v0.2.5 | −1.38 | −1.53 | −1.58 | −1.12 | −1.06 | −0.79 | −0.61 |

Worker ESI take-up is −0.065 (band −0.10 to −0.03). Child crowd-out is 0.55 (band 0.25 to 0.55).

**Not run; deferred to v0.3.** The preregistration names three more held-out comparisons:
- Saltzman (2019) by age. It needs his published JHE table and fixed-subsidy design verified first.
- The CMS OEP 2025→26 change by age band.
- The D34 ACS 400%+ age share.

They are logged as unrun (W19) rather than dropped.

## Sensitivities (preregistered; reported, never selected)

See `results/validation_v2/v025_fit/sensitivities/`.

| Form | β at knots (ages 28.5 … 63) | Loss (Σz², 8 moments) | Max Tebaldi gap | Young/old |
|---|---|---:|---:|---:|
| **Primary: seven-knot linear** | 35.49, 35.09, 36.31, 28.96, 31.69, 25.69, 25.87 | 0.095 | 0.004 pp | 2.02 |
| Step (Tebaldi's literal bins) | 35.45, 35.27, 35.26, 30.07, 30.50, 26.45, 25.81 | 0.092 | 0.003 pp | 2.02 |
| Monotone-constrained knots | 36.30, 36.26, 36.24, 31.59, 31.59, 25.78, 25.76 | 3.51 | 0.23 pp (44–49, z −1.69) | 2.06 |
| Quadratic ln β(age), 3 parameters | 35.75, 34.86, 33.51, 31.76, 29.68, 27.35, 25.48 | 5.65 | 0.26 pp (38–43, z +1.19) | 2.01 |
| Oldest-adult family rule (primary knots, no refit) | primary | 0.65 | | 2.03 |
| CommCare at the FY2011 CPI-U basis (W10) | primary | | | CommCare −28.3 vs. −27.8 |

What the forms share: β is flat to about age 40, falls through the 40s and 50s, and is about 26 at 56 to 64. The non-monotone dip at 44–49 in the primary fit mostly disappears in the step form. The quadratic keeps every bin within 2 SE, so under the consensus nested rule (W1) it would have been accepted. The owner chose the exact seven-knot match instead. Policy scores were not rerun under the sensitivities.

## Disclosures: inputs and structure not fit to the literature

The v0.1/CBO audit (`docs/research/age_beta_consensus/audit_v01_holdovers.md`, confirmed by Gemini) found no CBO-fitted behavioral value left in L.

**CBO-derived level inputs.** These set levels, not behavioral responses.
- The base-year coverage mix: children at CBO levels; adults at CBO rates for uninsured, nongroup, other and ESI (`base_file/R/09_medicaid_adjust.R`). The imputation targets CBO's implied 4.7M additional dual-covered children; the base file holds about 6.3M dual Medicaid+ESI children aged 0 to 18 (about 1.5M reported, about 4.5M imputed). The dual-coverage shifter calibrates to that imputation.
- Person weights adjusted to CBO's civilian non-institutional population (stage 1 only). Social Security area population ratios enter only as growth factors in projection years.
- The Marketplace level and the Medicaid target (74.4M).
- Medicaid per-enrollee cost and FMAP shares (CBO 62539).
- Medicare buy-in administrative loads (CBO WP 2020-08). Provider prices come from EDGE ratios.
- Synthetic-firm sorting constants (CBO WP 2021-15).
- P.L. 119-21 churn, procedural share and procedural ratio (CBO 61837).
- CBO macro and demographic projections. The projection runner now defaults to statutory drift; CBO alignment is an opt-in diagnostic.

**HISIM2 structure kept as an assumption.** These are flagged for v0.3.
- Expected log consumption utility.
- The worker WTP weight 1/3 + wage percentile/3.
- The 30% budget constraint.
- Nest parameters μ = 0.5.
- The sqrt family equivalence scale and CBO's income bands.

**Hand-set constants.**
- Medicaid OOP share (2%) and the $1,000 consumption floor.
- Shifter shrinkage and cell-size minimums.
- The ESI plan design and 2026 premium growth.
- The aggregate family deductible multiplier (2).
- Buy-in λ = 0.1, which is not identified.
- Public-option loads and pass-through.

Under `real_plans`, the Marketplace plan designs come from the CMS PY2026 plan-attributes PUF.

## Internal checks (not empirical validation)

- Coverage changes sum to zero within 1e-12 on every policy row. In-net ledger lines sum to net federal cost with zero residual where net cost is defined.
- With the new switches off, the code reproduced the v0.2.4 fixture bit-identically. A slow test checks that flat age knots reproduce the scalar run exactly, including the employer compensating-variation firm signal.
- Public option: the inner CSR loop hit its 60-iteration cap six times at bracket points (largest gap 6.3e-5). v0.2.4 hit it twice (3.7e-5).

## Next step (v0.3)

1. **Income heterogeneity in the logit scale, identified from Tebaldi's Tables S2/S3** (premium coefficient linear in income by age bin and year). First decompose the >400% FPL miss into behavioral response and scope (off-exchange, OEP vs. effectuation).
2. **Decompose the enhanced-credit ESI loss** into firm offer drops and voluntary switching. It is now the dominant miss, and it drives the insured shortfall.
3. **Replace the HISIM2 assumptions listed above with sourced values, one preregistration each:** μ, the budget constraint, the WTP weight, the Medicaid OOP share from MEPS, and the ESI design from KFF EHBS.
4. **Close the buy-in ledger with offers on.**
