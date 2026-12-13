# Fact check: `notebook_export/` (2026-12-13)

Scope: the four files in `notebook_export/`, checked against the repo at `daaa850` (tag `v0.2.0`). I checked the repo's own files and saved outputs. I re-ran no model code.

## What is clean

- **02_PROMPT_CODEBASE.txt**: all 35 embedded files are byte-identical to the repo.
- **03_HISIM2_SPEC_AND_OUTSIDE_MODELS.md**: all six embedded files (`AGENTS.md`, `hisim2_spec/*.md`, `references/other_model_estimates.md`) are identical to the repo.
- **01_PROMPT_RESULTS_AND_MISS_MAP.md**: `RESULTS.md` and all five embedded results CSVs are identical to `results/`. In the saved CSVs the ledger identity holds (max residual 7.8e-14) and coverage sums to zero on all 12 rows.
- **04 slides PDF** is identical to `healthcare_model_slides.pdf`.
- Nearly all headline numbers in the prose and slides match the CSVs: insured, MKT, ESI, bench, net cost, offers lost (4.77M / 3.45M), any-source Medicaid, MediKids dual (+16.75M), BHP/1332 range, the 42-test count, and the 283.4M population.
- Tool and data claims check out: PolicyEngine, CMS PY2026 plan PUF, SCF 2022, MEPS-IC 2025, SUSB 2022, the nested logit for singles, the 2021 log-utility form, and the state-FMAP ledger.

## Errors to fix (ranked)

1. **The temporary-extension employer response may not be held out.** `offer_temp_mult = 0.4` (`00_params.R:331`) scales the offer slope in the `eptc_temp` run. It has no documented source. It equals the ratio of the S14 kappas (9.75e-5 / 2.45e-4 = 0.398), and the S14 temporary kappa was "refit ... employer -2.10M" (`00_params.R:320-323`), which is CBO S.3385's ESI number. The D72 ratio is also 0.398. If that is where 0.4 came from, the "within 0.1M of CBO" claim for the through-2028 extension partly rests on a parameter fit to that CBO score, which breaks working rule 1. Confirm where it came from. If it came from the CBO fit, flag the `eptc_temp` row or replace the multiplier with a non-CBO value. The L config overrides only beta, theta, mu and `offer_kappa_size`. It inherits every other d72 default, so the remaining inherited defaults deserve the same audit.

2. **Slide 10, "Run ~35%–42% high."** Permanent: 49.7 / 35.0 = +42%. Temporary: 45.3 / 27.6 = **+64%**. The range is wrong.

3. **Slide 10, reason 3 points the wrong way.** CBO's $35.0B is a 10-year average of *nominal* FY26-35 costs, so it includes later years with higher premiums. A one-year 2026-dollar number should be compared with CBO's early-year cost, which is lower than the average. So the timing difference likely makes the overshoot larger, not smaller. The same problem applies to the P.L. 119-21 comparison (2026 dollars against a nominal 2027-34 average).

4. **Slide 3, "families via 12-alternative GNL."** `fm_alts` in `08_family_utility.R:38` has **26** alternatives.

5. **"CBO 61377 (expansion repeal): 38% to 56% uninsured share"** (slide 5, miss map row 2, `render_report.R:429, 2234, 2528`). CBO 61377 has no expansion-repeal option. Its only repeal is of the Eligibility and Enrollment rule. Its uninsured-to-Medicaid-loss ratios are 26% to 50% (Options 1-5), not 38-56%. PROMPT's 62.8% is hardcoded in `render_report.R:433` and appears in no saved output under `results/`. Find the source or drop the comparison.

6. **The "Option A SIPP volatility" test is not SIPP-based** (slide 12, miss map row 7, `historical_tests.csv`). `run_historical_tests.R:84` applies hand-set dropout probabilities (8% / 35% / 15%) by CPS annual weeks and hours. The comment says they are "grounded in" Urban lines 908-940 and 1815-1840. Neither passage contains those numbers. Three more problems:
   - The comparison works against the slide's recommendation. Without the SIPP option, the model loses 28.3% of targets against Urban's -27%. "Option A" loses 24.4%, which is further from Urban. Swapping in Option A moves the model away from Urban, not toward it.
   - "% of target lost" (−d_MCD / applicable adults) and Urban's "−27% average monthly expansion enrollment" use different denominators.
   - "Option A" is also the name used for Calibration A in the validation scorecard ("Option A −26.11"). Rename one of them.

7. **The frozen 2027 forecasts and backcast values come from a pre-lock build** (01 §7–8, slides 6 and 11). `prospective_2027_forecasts_addendum1.csv` was committed Dec 11 (`f410b32`), before the D87/D88 code fix and the D89 refit that produced β = 58.09 (Dec 12). The locked L gives slightly different numbers (`prospective_2027_newL_ungraded.csv`: 14.58M, 17.79M, IA −40.5%, MT −33.4%, NE −33.6%). The scorecard backcasts (−26.48, +52.35, −31.42) are also the `old_L` column in `d89_refit/`. New L gives −26.46, +51.70, −31.27. Keeping the bets frozen is the right call, but the bundle presents them as output of the β = 58.09 model. Add one line saying which build made them.

8. **Miss map row 1: "PTC cost (+$49.7B)".** $49.7B is the net federal cost. Gross PTC is $67.1B.

9. **Miss map row 5: "moves subsidized households into gold or uninsurance."** Under silver loading, Marketplace enrollment at 250-400% FPL *rises* 52%. The model moves people into the Marketplace and into gold, not into uninsurance.

10. **Miss map row 3: "year-one attrition is ~4x slower below 400% FPL."** This is unclear and has no source. The data say the model's 2026 decline at 150-300% FPL (−32% to −41%) is about 4-8x the observed OEP decline (−5% to −7.5%). State it that way.

11. **Slide 3, "premiums loop ... until premiums match the medical claims."** `10_premium_loop.R` holds the base-year claims-to-premium ratio fixed (φ = R(φ)/R₀). It does not require premiums to cover claims, and the modeled base ratio is 1.047 against CMS's 0.842.

## Inconsistencies and omissions

- **Family Glitch is counted as a hit on slide 5 and a miss in miss map row 2.** Slide 5 also puts PROMPT's +0.45M MKT next to CBO's +0.44M, but CBO's +0.44M is *insured*. CBO's nongroup gain is +0.99M, about twice PROMPT's.
- **The Arkansas work-requirement backcast misses badly and is never reported.** PROMPT has 75.8% (baseline) or 51.1% (Option A) of targeted adults losing Medicaid, against Sommers' ~25%. It appears in `historical_tests.csv` and in none of the hits, misses, miss map or slides.
- **RESULTS.md is stale but presented as current.** It says branch `v0.2-rebaseline`, "Nothing has been pushed or tagged," and "Push and tag v0.2 after [the offers-fixed decomposition]." The repo is on `main` with tag `v0.2.0`, and the slides list that decomposition as v0.3 work. It also still treats L and A as co-equal and includes MediKids, both changed in `dfcc9a4` and `354d8f7`.
- **Miss map rows 1 and 7 name parameters that don't exist.** "`eo_kappa_size`" should be `offer_kappa_size`. "`offers = none`" is really `offers = list(mode = "none")`.
- **The bundle contradicts the no-refit rule.** `00_params.R` (header) and `hisim2_spec/01_household_choice.md` both say parameters are "to be tuned to CBO's published policy responses (indirect inference)," which contradicts working rule 1 and the slides. The `00_params.R` header also calls d72 (β 8.3e-4, θ 0.0255) the default. NotebookLM will surface both. Add a note to 03 or to the bundle header saying the HISIM2 spec describes CBO's model, and that PROMPT v0.2 is defined by `v02_literature.R`.
- **"COMPLETE R CODEBASE" overstates what 02 contains.** It holds `choice_model/R/`, one config and two scorecard scripts. It omits `base_file/R/` (CPS, PolicyEngine and wealth build), `data_build/` (firms, plan PUF), the `run_*.R` drivers, `render_report.R`, the A config and the tests.
- `references/other_model_estimates.md` points to `othermodelestimates.html`, which does not exist.
- **"Calibrate once"** (slide 2) skips the D89 beta-only refit after the D87 code fix. It's fine, but worth one clause.
- **"Score 5 major health bills"** (slide 4): two of the five, the public option and the Medicare buy-in, are stylized designs with no bill or CBO score.
- **Benchmark sources are named two ways.** `benchmarks.csv` labels the public-option source "CBO / Urban / RAND envelope," while the slides say "no CBO score."
- **Slide 10's baseline claims can't be traced.** "$737 vs $741/mo" and "PTC outlays in CBO's ~$90-100B range" appear only in `healthcare_model_slides.qmd`. No saved output backs them.
- **Miss map row 4's claim has no recorded run.** "Raising θ ... pushes base loss ratio above 1.25" appears only in `render_report.R:2543`.
- **The two calibration moments only meet at their band edges.** CommCare sits at −27.0, the band edge. Tebaldi pooled sits at −5.0 against a −5.68 target, near the other edge. The slides say "Fitted" without noting this.

## Parameter audit: CBO-fitted values the locked config could inherit from d72

I read every default in `cm_params()` and checked whether `v02_literature.R` overrides it or whether the code ever reads it under L. I did not audit `base_file/` or the base file's targets.

| Default | CBO-fitted? | Live under L? |
|---|---|---|
| `offer_temp_mult = 0.4` | Yes (ratio of the S14/D72 kappas fit to S.3385) | **Yes**: `eo_kappa()`, `11_employer_offers.R:393` |
| `offer_kappa`, `offer_kappa_temp` | Yes (60437, S.3385) | No: unused once `synthetic_firms_file` is set (`11_employer_offers.R:390-391`) |
| `beta` (2019 form) | Yes (joint refit) | No: replaced by `beta_single_2021` in 2021 mode (`00_params.R:750`) |
| `un_debt_theta` default | Yes (61734 / loss ratio) | Default not used, but **the override is itself a rounded CBO fit**: L sets θ = 0.025 (D82a, owner, 2026-12-10, no source recorded), which is the D72 value 0.02552 rounded. D72 was jointly fit to CBO 60437, S.3385 and R0. β = 58.09 was fit with θ held there. |
| `spend_scale = 1/1.1253` | Loss-ratio stand-in | No: overridden to 1 |

Everything else either comes from CMS, MEPS, MEPS-IC, KFF or SCF data, or is a labeled assumption that wasn't fit to any score (`budget_frac`, `tier_prem_ratio`, `ledger_dual_cost_share`, `mbi_lambda`, ...), or is switched off under L. `fam_obs_tie2` and `fam_pub_dominance` are code fixes (D87/D88), not fitted values. Result: two live values trace to CBO fits: `offer_temp_mult` (the agreed replacement is in `docs/offer_temp_mult_derivation.md`) and θ = 0.025 (found later by the Researcher review; it needs a decision and a β refit). Other CBO-derived inputs that are not score fits: the base file's population reweighting, its Marketplace level (`level = "cbo"`) and its Medicaid imputation target (74.4M, `09_medicaid_adjust.R`); and the P.L. 119-21 inputs from CBO 61837 (churn 10%, procedural share 70%, `procedural_ratio` = 1). The 70% has an independent near-match in KFF's unwinding tracker (69% procedural). The other two have no non-CBO source yet.

## Where the errors come from

Most of the errors trace to three files: `healthcare_model_slides.qmd`, `choice_model/scorecard/render_report.R` (Tab 7 miss map) and `results/scorecard_v02/RESULTS.md`. Fixing them there and rebuilding the bundle covers almost everything above. Item 1 is a model-integrity question, not a wording fix.
