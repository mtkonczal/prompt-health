# Base file v5, D37b: household-coherent dual-Medicaid imputation (decisions and pre-registered expectations)

Written 2026-12-01, BEFORE any v5 build or scenario run. Status: lead-authored, no independent review yet (Neon/Gemini excluded; reviewer pass pending). **Empirical-meaning flag:** it changes which children are labeled "ESI plus Medicaid" (dual) versus "Medicaid only" in the base file. Default stays the v4 behavior; v5 is a separate build, v4 files are not overwritten.

## 1. Diagnosis (v4 persons file, `scratch/d37b_diag.R`, `d37b_diag2.R`, `d37b_diag3.R`; all weighted, children 0-18 reporting ESI)

- Imputation draws a person-level uniform `u_replace` (`base_file/R/09_medicaid_adjust.R:~130`). An imputed ESI child keeps ESI (dual) with probability `1 - q` and loses ESI (Medicaid only) with probability `q`, independently across siblings.
- The ESI-stratum imputation rate is at its upper bound: every eligible nonreporting ESI child is drawn (no undrawn eligible ESI children remain in any FPL band). So the pool binds, and which of these children are dual (4.54M) versus replaced (4.13M) is decided only by the coin flip. Reported duals are 1.51M.
- Coherence: among imputed-only HIUs with two or more ESI-reported children getting Medicaid, **66% of children (4.31M) sit in HIUs with one dual child and one replaced (Medicaid-only) sibling**. Reported duals are family-coherent: among HIUs with two or more such children and any reported dual, 76% are all-dual families and 24% split (family counts, first-child weights; `d37b_diag.R`).
- Implication: the "observed dual" flag identifies the imputation draw, not household behavior (as `p4_t3d_design.md` already warned). An ECD1 shifter calibrated to it inherits the artifact.

## 2. Change (default OFF)

`adjust_medicaid(..., dual_draw = "person")` (default, v4 behavior, bit-identical). `dual_draw = "hiu"`: the replace-versus-dual draw is shared within an HIU. Implementation keeps the same RNG stream (same `runif` calls in the same order) and then sets each person's `u_replace` to that of the first person (by `pid`) in the same `hiu_id`. Nothing else changes: same rates `r`, same `q` (the optimizer is untouched), same eligibility, same seed. The imputation draw `u_draw` stays person-level (eligibility-driven, rate 1 for the ESI stratum).

Not done in v5 (stated, deferred): forcing imputed siblings to follow a reported-dual sibling; making `q` depend on income or state; any change to CBO targets.

## 3. Pre-registered expectations (mechanism, then size)

1. **By construction:** the share of imputed-only multi-child HIUs with mixed dual and replaced status falls from 66% (children) to 0% among children eligible on the same draw. Failure: any mixed HIU where all siblings were drawn on the stratum "esi".
2. **Aggregates move only by sampling noise.** Same `q` and rates, but clustered draws raise the variance of realized totals. Expected realized dual children 4.5M +/- 0.3M (v4: 4.54M); realized children's ESI and Medicaid totals each within 0.3M of the v4 realized values. If any exceeds 0.3M, the version is **not** re-seeded to chase v4; it is reported and the seed sensitivity (3 seeds) is shown. Pass/fail is reported, not tuned.
3. **Family-level moments (the point of the change):** the 4.3M children in mixed HIUs split into all-dual HIUs and all-Medicaid-only HIUs at about `1-q` and `q` of HIUs (q about 0.48 for children). HIU-weighted all-dual share about 52% +/- 8 points.
4. **Choice-model consequence (not run in this pass).** Expected: observed ECD1 HIUs become a coherent set (all kids dual), so the T3d covariate arm A fits better, and the dual wraparound range in `p5_medikids_stage1_results.md` narrows, but I do not pre-register a size. The base-year choice-model calibration must be rerun on v5 with the full gate chain before any score uses it. Expected failure mode to watch: the family model's observed-alternative tie-break (`R/09_family_calibrate.R:28-41`) may shift mass between EF1 and EPO1 observed matches; that would show as a change in the base-year shifters, not as a regression.
5. **No claim about truth.** The random-within-stratum split is replaced by a household-coherent random split. It is still an imputation with no behavioral content. It removes a known artifact; it does not identify dual take-up.

## 4. Checks and acceptance

Default path: `adjust_medicaid()` on the same inputs returns identical `p` (all columns) with `dual_draw = "person"` versus the committed code. v5 path: expectations 1 to 3 printed in a new `base_file/output/v5_dual_checks.csv`. v4 files untouched. Owner decision still open: whether v5 replaces v4 as the default base file (this document does not make it so).

## 5. Results (2026-12-01, `scratch/d37b_v5_checks.R`; builds tagged `chk` and `v5a`, v2 files untouched)

- **Default path identity: PASS.** The `person` build reproduces the committed v2 persons file (`all.equal`, all columns).
- **Expectation 1: PASS.** Mixed dual/replaced share among multi-child imputed ESI HIUs: 66.5% of children (v2) to 0% (v5a).
- **Expectation 2: PASS (inside the 0.3M band, not tuned).** Children (M), v2 to v5a: Medicaid 37.31 to 37.31 (the eligibility draw is unchanged), uninsured 3.56 to 3.56, ESI 38.39 to 38.19, dual 6.51 to 6.31. The 0.20M drop in ESI and dual is one realization of the clustered draw; the 3-seed sensitivity was not run because the pre-registered trigger (more than 0.3M) did not fire. Single seed, so the sampling variance of this change is not measured.
- **Expectation 3: PASS.** HIU-weighted all-dual share 55.8% (pre-registered 52% +/- 8).
- **Not done:** v5 is only the first build step (`run_base_file.R`, tag `v5a`). The reweight, marketplace, and wealth steps (`run_reweight.R`, `run_marketplace_adjust.R`, `run_wealth_impute.R`) still hard-code v2/v3/v4 file names, so a full v5 chain and any choice-model rerun (expectation 4) are not run. No reviewer pass yet. Owner decision on making v5 the default is open.

## 6. Addendum 1 (2026-12-01, committed BEFORE any choice-model run on v5): chain results and the soft test

**Chain (base-file only, already run).** Plumbing added (`HISIM_BASE_TAG`, `HISIM_DUAL_DRAW` in `run_base_file.R`, `run_reweight.R`, `run_marketplace_adjust.R`, `run_wealth_impute.R`; unset = committed chain). Identity chain (`chk`, person draw) reproduces the committed v4 persons file and v4 wealth file exactly. v5 chain (`v5a`): children (M) v4 to v5a: Medicaid 37.28 to 37.28, uninsured 4.43 to 4.43, marketplace 2.07 to 2.07, ESI 38.37 to 38.23, dual 6.04 to 5.90; adults 19-64: Medicaid and uninsured unchanged, ESI 123.89 to 123.92.

**Soft test (analysis only, no refit, D28).** Run `choice_model/analysis/p4_t2b_anchors.R flat` (Session 14 config, current parameters, fit on v4) on v4 and on v5a (via `HISIM_BASE_FILE`, a one-line change to the analysis script). Expectations, mechanism first:
- Mechanism: v5 removes sibling-level dual/replaced mixing, so more families are wholly ESI-only or wholly Medicaid-only. The singles and family shifters are re-solved exactly to v5 base coverage by cell, so base-year coverage reproduces by construction (check: R0 and convergence flags pass). The anchors (60437 insured, employer, marketplace, Medicaid; S.3385 employer) move only through the family-structure channel.
- Size: each anchor changes by less than 0.15M insured / 0.10M employer relative to the v4 run. If larger, report it as a surprise and do not tune. Direction not pre-registered for Medicaid (two channels: fewer ECD1-with-mixed-siblings, but the same eligible pool).
- Not tested here: MediKids. Its Stage 1 and 2 runners are locked to the v4 file's md5 and pre-registered hashes; a v5 rerun needs a new pre-registration and runner and is left to the owner's choice. Gates: `choice_model/R` is unchanged, so the gate chain was not re-run; it covers model code, not the base file.

## 7. Soft-test results (2026-12-01; `scratch/anch_v4.csv`, `scratch/anch_v5.csv`; no refit, parameters fit on v4)

60437 permanent (kappa 2.45e-4), v4 to v5a: insured +3.41M to +3.34M (-0.075M), employer -3.50M to -3.45M (+0.053M), marketplace +6.60M to +6.54M, Medicaid +0.501M to +0.499M, outside -0.19M to -0.25M, benchmark premium -4.87% to -4.51%, offers lost 2.70M to 2.67M. S.3385 temporary: employer -2.10M to -2.07M, insured +4.04M to +3.96M. R0 1.0347 to 1.0316 (theta was fit to R0 = 1.035 on v4 and is not refit). **Pre-registered bounds (insured < 0.15M, employer < 0.10M): all met.** Reading: the family-structure change moves the anchors by about 2% (insured) and 1.5% (employer); no anchor leaves its prior position relative to CBO's targets in a way that changes a conclusion. The R0 and premium moves are the largest relative shifts and come through the premium loop. Not tested: Medicaid-loss switches and MediKids. Unreviewed.

## 8. Reviewer log

(pending: Opus 5.5 read-only pass on this document and the code)
