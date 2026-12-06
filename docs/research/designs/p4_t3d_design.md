# Phase 4 T3d design: ECD1 (child on employer plan AND Medicaid) own shifter and observed match

Design only. No code, no R run, no edits outside this file. Roadmap item 2 (`pick_back_up_sunday.md` section 6), decisions D37(a), D37a/b, D39(c), D46 (`PROGRESS_PLAN.md`). Diagnosis: `choice_model/output/p3_pubchild_diag.md` and `p3_dual_convention.md`. Line cites are to the main checkout.

## 1. Root cause (verified in code)

1. A child in cover code "D" is typed ESI: `fm_member_type()` returns the plan type for `cover %in% c("F","S","D")` (`R/08_family_utility.R:66`). ECD1 gives pub kids "D", everyone else "F" (`:54`). So **ECD1 and EF1 have identical member-type vectors** (all ESI).
2. The observed type is ESI-first: `obs_type` = ESI if `cov_esi_adj == 1`, before Medicaid (`R/07_family_data.R:117`). An observed dual child is therefore observed "ESI".
3. `fm_observed_alt()` scores each alternative by weight of members whose type equals `obs_type`, ties to the earlier alternative in `fm_alts` (`R/09_family_calibrate.R:28-35`, ties via `max.col(..., "first")`). EF1 precedes ECD1 in `fm_alts` (`R/08_family_utility.R:38`), so ECD1 can never win. That is why zero HIUs are observed on ECD1.
4. The shifter has only coverage-type terms: `sum_t N_t(alt) delta_t[cell] + tau(tier)` (`R/09_family_calibrate.R:80-86`, `fm_apply_shifters`). Because ECD1 and EF1 have the same N_t, they get the same shifter. ECD1 differs from EF1 only through cost (the D child pays Medicaid cost sharing) and the GNL nest shares (D counts half employer, half public, `R/08_family_utility.R:292-294`), and it is price-tied with EPO1 (`p3_dual_convention.md:73-75`). Nothing in calibration anchors its mass; the 38% (`p3_dual_convention.md:64`) is an uncalibrated by-product.
5. Consequence already measured: 89% of the family-gain Medicaid number comes from mass leaving ECD1/ECD2 (`p3_pubchild_diag.md:15`).

## 2. Proposed switch

`cm_params(fam_ecd_shifter = FALSE, fam_ecd_damp = 0.5)`. Parsed in `R/00_params.R` like `fam_segment` (default at `:401-403`, env flag in the line at `:627`, validation block near `:470-480`). Env names `HISIM_FAM_ECD_SHIFTER`, `HISIM_FAM_ECD_DAMP`. `fam_ecd_damp` is the Newton damping, as `fam_segment_damp`. Add a `fam_ecd_cells` option only if a sensitivity is wanted; default pooling follows `fm_member_cells`.

**OFF path is bit-identical** because every new code path is guarded by `isTRUE(prm$fam_ecd_shifter)`, the same pattern as `seg_on` (`R/09_family_calibrate.R:107-115`): no new column, no new calibration loop pass, `cal$dual` is NULL, and `fm_apply_shifters(..., dual = NULL)` skips the new term. The `identical(fm_apply_shifters(...), F$cal$shift)` guard (`R/16_scenario.R:84`) keeps working.

### What identifies it (and what does not)

- Observed dual child: `cov_esi_adj == 1 & cov_medicaid_adj == 1 & A_AGE < 19` among modeled members of family HIUs (the two flags already exist in `mem`, used at `R/07_family_data.R:60,117`). No new data needed.
- The adjusted flags reproduce CBO's children rows by construction, with duals counted in both (`p3_dual_convention.md:85`; base file target comment `base_file/R/09_medicaid_adjust.R:20-28`). Reported magnitudes: dual children 6.04M in the base file, 5.24M of them modeled pub duals, 0.81M held constant (`p3_dual_convention.md:71-72,104`); predicted D children in the base 4.74M ECD1 plus 0.30M ECD2 (`p3_pubchild_diag.md:36-37`).
- **Limit, stated plainly:** the base file imputes Medicaid onto ESI children by a fixed-seed random draw within strata (`base_file/R/09_medicaid_adjust.R:25-27`, "ADDED to employer coverage"). So the observed dual flag identifies the imputation, not household behavior. The T3d shifter will calibrate the model to the imputed duals. Whether to change the imputation (D37b: for example tie it to eligibility under the state rules and to whether the child is enrolled) is a **base-file v5 question needing owner sign-off (D46/D39). Keep it separate: T3d does not touch `base_file/`.** Also not found: the count of observed dual children whose modeled `pub` flag is FALSE (they cannot be represented by cover code D because D requires `kid_pub`, `R/08_family_utility.R:54`); report it as a diagnostic.

## 3. Functions to change (all under `choice_model/R/`)

| Where | Change |
|---|---|
| `08_family_utility.R:262-268` area | New `fm_dual_counts(fam)`: unweighted count of "D" members per HIU and alternative (H x J), the count twin of `fm_dual_weights()` (`:263-269`). |
| `08_family_utility.R:250-258` `fm_type_counts(fam, dual = FALSE)` | With `dual = TRUE` return an extra `ND` matrix. Default path unchanged. |
| `09_family_calibrate.R:28-41` `fm_observed_alt()` | New optional arg `obs_dual`. When given, tie-break among alternatives with the maximal member-type score: pick the one that maximizes weight of members with (cover "D" and observed dual) minus weight with (cover "D" and not observed dual), then the earlier alternative. This is a secondary key only, so it changes the chosen alternative only where the old rule was a tie (EF1 versus ECD1, and ECD1 versus EPO1 only where types tie), never the type match score. `matched_share` unchanged. |
| `09_family_calibrate.R:80-86` `fm_apply_shifters()` | New optional arg `dual = NULL` = `list(g = named cell vector, ND = H x J, cells = per-HIU key)`. Adds `ND * unname(g[cells])` after the type terms, same operation order. |
| `09_family_calibrate.R:88-` `calibrate_member_shifters()` | New block behind `dual_on`: target = observed dual weight by cell (cells from a pseudo-type, same pooling `min_cell_n`); extra Newton step on `g` with `fam_ecd_damp`, form as the segment step (`:134-139`); included in the `worst` convergence criterion; return `cal$dual`. The ESI and MCD type targets are unchanged and recomputed with the same observed-alternative indices (ESI count under ECD1 is the same as under EF1, so they stay reachable). |
| `10_premium_loop.R:84-92` | Pass `obs_dual`, `tc` with `ND`, and `prm` through (only when ON). |
| `16_scenario.R:81-85` and `:196-212` | Carry `cal$dual`; add `dual` to both `fm_apply_shifters` calls (scenario recompute for changed HIUs: update `tc$ND[struct, ]` from the changed members exactly as `tc$N` is, `:200`). `fm_observed_alt` is not re-run in scenarios (`:220`). |
| `11_employer_offers.R:355-366` | Same: update `tc$ND` for changed HIUs and pass `dual` at `:366`. |
| `13_projection.R`, `13b_projection_fast.R:66` | Not in scope (projection years guard, as T2a to T3a); add a guard that stops when ON. |

## 4. Mechanism and pre-registration notes (what it should do to children's Medicaid vs ESI)

- **Base year:** observed ECD1 HIUs become nonzero (the HIUs now matched to ECD1 are mostly those currently matched to EF1, 35% in the offer-family group, `p3_dual_convention.md:70`). Predicted D mass per cell is forced to the observed dual mass. Aggregate predicted D (4.74M + 0.30M) is already within about 10% of observed modeled pub duals (5.24M), so the aggregate may move little; what changes is **where** the mass sits (by cell and by HIU), and that ECD1 now has a shifter independent of EF1. Do not pre-register a large aggregate shift; the honest expectation is a reallocation within ESI-family HIUs between EF1 and ECD1 and EPO1.
- **Scenarios (ePTC, family glitch, Switch A/B):** today ECD1 and EF1 are shifter-tied, so a price change moves mass out of ECD1 as freely as out of EF1, and ECD1-to-SM1 flows are relabeled as Medicaid gains (the 0.42M artifact). With a calibrated, probably positive, g the dual alternative is stickier, so mass leaving ECD1 falls and the children's Medicaid gain from the ECD1 artifact (89% of the family gain) should fall. Direction on ESI: smaller ESI loss in those families. Sign of g is not known in advance; register both outcomes and report old versus new side by side. Under the any-source count (D35), duals stay in Medicaid and ESI; under the primary-source (ESI-first) count they remain ESI only, so the reported changes differ between conventions (report both, per D36r).
- **Does not touch the children's Medicaid LEVEL** (unlike D37b, which would).
- No refit to CBO values (D28); CBO's +0.5M/+0.1M and the 4.6M dual figure (D41(c)) are held-out checks and ungraded until pre-registered.

## 5. Tests and gates

New `choice_model/tests/test_ecd_shifter.R` (header style as `test_displaced_income.R:1-12`; run `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_ecd_shifter.R`):
1. Synthetic HIU with a dual child and an ESI-only child: the tie-break picks ECD1 for the dual HIU, EF1 for the other; with `obs_dual = NULL` the result equals the old `fm_observed_alt` output (identical `idx`).
2. `fm_dual_counts` agrees with `fm_dual_weights` divided by member weights.
3. Param tests: default FALSE; bad values error; env flag parses.
4. Base calibration ON (about 1.5 min): observed ECD1 HIU count above zero; predicted D weight per cell equals target within `tol`; ESI/MCD/MKT/OFF targets still hit; `fm_apply_shifters` reproduces `cal$shift`.
5. Base calibration OFF: `identical()` to the default calibration; scenario state with no policy change reproduces base probabilities ON.
Add `test_ecd_shifter` to the `for t in ...` list in `choice_model/ops/run_gates.sh` (line with `test_displaced_income`), and add `"fam_ecd_shifter", "fam_ecd_damp"` to `new_fields` in `choice_model/tests/test_params.R:45-47`. Existing gates ident_legacy, ident_new, projid prove OFF identity.

## 6. Risks

1. **Identification circularity:** targets are the base-file random duals (section 2); ECD1 inherits any bias of D37b. Needs the v5 decision before ECD1 is trusted for Module B.
2. **Ties are the whole problem:** ECD1 and EPO1 are price-equal (`p3_dual_convention.md:73-75`); with a new g, ECD1 versus EPO1 is identified only by the observed dual flag, which is imputed. Small cells: pooling follows `min_cell_n`; a cell with zero observed dual weight must stop (like the existing "Cells with zero target" stop, `R/09_family_calibrate.R:96-98`) or pool.
3. **Observed duals with `pub` FALSE** cannot be D; their count is unknown (not found). They stay on EF1.
4. **Scenario extrapolation:** g is estimated at low-income child cells; scenarios with children at 200-600% FPL use the donor-cell pooling (roadmap item 4). Bracket, do not claim.
5. Held-constant duals (0.81M) never enter the choice model (`p3_dual_convention.md:104`), so they are unaffected.
6. Convergence: extra Newton block may need `fam_ecd_damp` below 0.5; the loop already stops loudly on non-convergence (`:143`).
7. Counts: the Medicaid ledger line treats dual-child ECD1 exits at full outlay (`R/18_ledger.R:272`); with ECD1 mass changing, the ledger child/CHIP Medicaid change moves with it (still an upper bound until D37b).

---

# v2 after review (2026-11-29). v1 above is left as written; where v2 differs, v2 governs.

Review: reviewer verdict APPROVE WITH CHANGES on the design and on the code draft (relayed by t4j). Draft code: `/private/tmp/claude-501/t3d_draft/` (not applied; `apply_patch_v2.py`, `README.md`).

## A. Citation errata to v1
v1 cited `p3_dual_convention.md` for several facts that are in `p3_pubchild_diag.md`. Correct cites: ECD1 37.9% and EPO1 3.3% at `p3_pubchild_diag.md:64,75,103`; observed alternative EPO1 40%, EF1 35%, PUB 8%, SPO1 5% at `:70`; price tie EF1=EPO1=ECD1 and the ECD1-versus-EPO1 tie at `:71-76`; predicted D children 4.49M (ECD1) + 0.30M (ECD2) = 4.79M at `:37` (v1 wrote 4.74M, which is the `p3_dual_convention.md:71` figure for families; use 4.79M for the diagnostic base). GNL half employer, half public for D members: `R/08_family_utility.R:286-287` (v1 cited 292-294). Projection guard sites are `R/13_projection.R:93` and `R/13b_projection_fast.R:116` (v1's `13b_projection_fast.R:66` is the moment loop, not a guard).

## B. The premise was too weak: where the problem mass sits
The mass that matters sits in EPO1-observed HIUs. In the two-parent offer group, observed EPO1 is 40% and EF1 35%, while the model puts 38% on ECD1 and 3% on EPO1 (`p3_pubchild_diag.md:64,70,75`); the diagnostic's own overlap row says the dual gain is 42% of the artifact and the rest is "Medicaid-only-observed children placed on ECD" (`:102`). ECD1 and EPO1 have the same price and out-of-pocket and differ only in the child's type label and GNL shares (`:71-76`).

Consequence for v1: the v1 person-level moment (dual persons by cell, target = D persons under the observed alternative) is **not** aimed at this mass. After the tie-break, HIUs with an imputed dual child are observed on ECD1, the Medicaid-only-kids HIUs stay observed on EPO1 with zero D under the observed alternative, and predicted D (4.79M) is about 9% below the observed-alternative D target (v1 cited 5.24M modeled pub duals, `p3_dual_convention.md:104`; the target actually used is D persons under the observed alternatives, not found as a printed number). So a single g will most likely be **positive and raise ECD1 mass everywhere, including in the EPO1-observed HIUs**. v1's statement that it "should reduce the ECD1 artifact" is withdrawn as a prediction; both signs and a null are possible.

**Pre-registration (v2).** Expected sign of g_dual: positive (aggregate below target). Expected effect of g_dual alone on ECD1 mass in Medicaid-only-kids HIUs: up or none. Expected effect of the EPO constant: predicted P(EPO) in those HIUs rises to the observed share, ECD1 mass there falls. **Failure criterion: if mean predicted P(ECD1) in the Medicaid-only-kids segment does not fall (ON versus OFF), T3d does NOT close D37a.** The family-gain overshoot (0.42M, `p3_pubchild_diag.md:37`) is the downstream held-out check; no threshold on it is set here and no refit to CBO (D28). A threshold on the segment fall (for example "at least half") is a proposal for the owner, not set.

## C. The HIU-level moment: evaluated, one recommended
Options: (1) v1 person-level D moment, pooled g. Identifies the aggregate dual mass only; cannot move mass between EPO1-observed and ECD1-observed HIUs, because both g and N_D act identically on every HIU. (2) A HIU-level moment on the alternative probabilities in the segment S_M = HIUs with an offer, `split_ok`, a public child and no public child observed on employer coverage (`obs_type`, `R/07_family_data.R:117`): predicted P(EPO1 or EPO2) = observed-alternative share on EPO in S_M, via a constant on EPO1/EPO2 in S_M. A target of zero D mass in S_M is not usable (a logit cannot reach zero; the log ratio diverges); the EPO share is below 1, so it is reachable and the stop rule checks 0 < target < 1.

**Recommendation: (2) is the moment that must pass T3d; (1) stays as its companion** (it keeps the aggregate dual mass equal to the target, so the EPO constant is not read as an aggregate fix). Both are on when `fam_ecd_shifter = TRUE` (`fam_ecd_epo = TRUE`, default inside the switch); `fam_ecd_epo = FALSE` gives the v1 behavior as a sensitivity. Risks of (2): the segment is defined by the OBSERVED outcome (kids observed Medicaid-only), so the constant is closer to a fixed effect than to a covariate-based shifter; it pins those HIUs near EPO1 in the base and carries into scenarios as a base-cell constant (the flag is fixed from the base, as the `fam_segment` exposed flag is). It cannot speak for HIUs outside S_M: for a Module B expansion, ESI-only-kids HIUs that become eligible are governed by g_dual alone, an extrapolation to be bracketed, not claimed.

## D. Other changes folded into the draft
1. Target confirmed: `WD[cbind(h, obs_idx)]` summed by cell (D persons under each HIU's observed alternative).
2. ONE pooled g by default (`fam_ecd_cells = "all"`; the imputation draws one rate per stratum, `base_file/R/09_medicaid_adjust.R:15-28`); `"band"` (income band, pooled to "all" below `min_cell_n`) is a sensitivity, and pooling uses the same quantity as the target (D members under the observed alternatives), not observed dual counts.
3. Tie-break uses exact equality (`score == mx`), so non-ECD HIUs and `matched_share` cannot change.
4. OFF: `fm_type_counts` returns no `ND` element; `cal$dual` is added to the calibration list only when ON (not even a named NULL). `check_defaults_identity.R` compares `eval_both` probabilities and pool ratios (header, lines 17-19), so it could not see a named NULL; the draft avoids it regardless, and `test_ecd_shifter.R` asserts `names(Foff$tc) == c("N","W")` and no `dual` in `Foff$cal`.
5. Diagnostics: `fm_ecd_report()` and the test print predicted EF1/EPO1/ECD1 mass by observed alternative (OFF versus ON), sign and size of g_dual and g_epo, the criterion line PASS/FAIL, and the one-line `table(fm_alts[F$oa$idx])` check.
6. Stale comment on `fm_dual_weights` updated (the calibration reads it when ON).

## E. What the result means
Not behavioral evidence. The targets are the base file's random dual imputation (`base_file/R/09_medicaid_adjust.R:25-27`, D37b), so T3d calibrates the choice model to that imputation; no inference about how families choose dual coverage follows until D37b is resolved in a v5 base file (owner sign-off, D46/D39). T3d, even if the criterion passes, does not by itself make the Module B child score defensible.

---

# v3 pre-registration (2026-11-29, written BEFORE any T3d run; nothing below has been run)

Review of v2 (relayed by t4j): the S_M criterion in v2 is **circular**. S_M conditions on the observed kid coverage (public kids observed Medicaid-only), so ECD1 can never be observed there; fitting P(EPO) to the observed EPO share in S_M mechanically lowers P(ECD1) there. It is a fixed effect on the dependent variable and is **not a test**. v2 section C's recommendation ("(2) must pass T3d") is withdrawn. Draft code: `/private/tmp/claude-501/t3d_draft/` (`apply_patch_v3.py`, `tests/test_ecd_shifter.R`, `analysis/p4_t3d_arms.R`; not applied, not run, R syntax unchecked).

## 1. Parameters (all default OFF; OFF path bit-identical)
- `fam_ecd_shifter` FALSE (master; the tie-break and the pooled person-level g_dual).
- `fam_ecd_epo` `"none"` (default) | `"segment"` (S_M, **fit check only**) | `"covariate"` (S_C, option A).
- `fam_ecd_dtype` `"esi"` (default) | `"mcd"` (option B, structural): for SHIFTER counts only, a D child enters as delta_MCD + g_dual instead of delta_ESI + g_dual (`fm_apply_shifters`: the ESI count is reduced and the MCD count raised by N_D before the type terms). Reporting types (esi_priority, any_source) and all calibration TARGETS by type are unchanged; the type targets are still hit by the cell deltas, so only the allocation of the shifter between ESI and MCD members changes.
- `fam_ecd_cells` `"all"` (default, ONE g) | `"band"` (sensitivity); `fam_ecd_damp` 0.5.

## 2. Arms (all base-year calibrations; `p4_t3d_arms.R`)
| Arm | Settings | Role |
|---|---|---|
| 0 | OFF | reference |
| 1 | shifter TRUE, epo none, dtype esi | g_dual only (the v1 design) |
| 2 | shifter TRUE, epo **segment**, dtype esi | **FIT CHECK, not a test** (S_M fitted; P(ECD1 in S_M) falls by construction) |
| 3 | shifter TRUE, epo **covariate**, dtype esi | option A |
| 4 | shifter TRUE, epo none, dtype **mcd** | option B, the reviewer's preferred structural test |

Definitions. S_C = offer (offer1 or offer2), `split_ok`, a public child: all `R/07_family_data.R` HIU fields, NOT conditioned on observed kid coverage. Subgroups inside S_C are defined from the DATA, the same in every arm: `mcd_only` (= S_M: no public child observed with employer coverage), `dual_obs` (at least one member is an observed dual child by the adjusted flags, `fm_obs_dual`), `other`. All statistics are HIU-weighted (`hu$W`).

## 3. Criteria (declared now)
- **A.1 (unfitted allocation):** in arm 3, mean predicted P(ECD1) is lower in `mcd_only` than in `dual_obs`. **A.2:** in arm 3, |predicted P(EPO1 or EPO2) minus the observed-alternative EPO share| is smaller than in arm 0 in EACH of `mcd_only` and `dual_obs`. A passes only if both pass.
- **B:** in arm 4, mean predicted P(ECD1) in `mcd_only` is at most 0.8 times its arm 0 value (a fall of at least 20%), with nothing fitted on S_M. The 20% is a declared, arbitrary round number, not derived; any smaller fall is reported as "no pass".
- **T3d closes D37a only if B passes AND soft check S1 below passes.** A alone cannot close it; arm 2 never counts toward it. If B fails, T3d does NOT close D37a, and the shifter mass problem is a D37b (v5 base file) problem.

## 4. Expected signs (mechanism, not only direction)
- **Arm 1:** g_dual > 0 (predicted D, 4.79M at `p3_pubchild_diag.md:37`, is below the D persons under the observed alternatives, 5.24M modeled pub duals at `p3_dual_convention.md:104`; the exact target is not printed anywhere: not found). Effect on P(ECD1) in `mcd_only`: up or none (g_dual acts on every HIU with a D child under ECD1, not only on imputed-dual HIUs). It is not expected to fix the problem.
- **Arm 2:** P(ECD1 | mcd_only) falls by construction. No inference.
- **Arm 3 (A):** g_epo > 0 and large (observed EPO 40% against predicted 3% in the two-parent offer group, `p3_pubchild_diag.md:70,75`). A constant on EPO1/EPO2 applied to ALL of S_C lowers ECD1 about proportionally in both subgroups; it can separate them only through cell covariates in the existing deltas. So **A.1 is expected to FAIL or be weak, and A.2 is expected to PASS in `mcd_only` and FAIL in `dual_obs`** (raising predicted EPO moves it away from the observed EPO share of about zero in dual-observed HIUs). A likely failing is informative: it says observable covariates do not separate Medicaid-only from dual-observed families, which is the identification limit of D37b.
- **Arm 4 (B):** ECD1 minus EPO1 in the shifter becomes g_dual (both children typed MCD), against delta_ESI minus delta_MCD under OFF. P(ECD1 | mcd_only) falls only if g_dual is smaller than the OFF ESI-over-MCD cell gap for those HIUs. g_dual > 0 is a counter-force, so the direction is **not known in advance**; the test prints g_dual and mean(delta_ESI) minus mean(delta_MCD). A null is possible.

## 5. SOFT scenario checks (soft because CBO comparators were already read, D28; no refit; computed with the existing scenario scripts)
Run `choice_model/analysis/p3_pubchild_probs.R` and `p3_pubchild_tables.R` per arm, with `prm$fam_ecd_shifter` etc. set after `cm_params_from_config` (a derived copy, `p4_t3d_soft.R`, to be written when R is free; the family-glitch fix experiment, families only, Session 14 config). Statistics are the diagnostic's, computed on the model count (D = ESI):
- **S1:** share of the Medicaid gain from ECD1/ECD2 outflows. OFF 89.4% (`p3_pubchild_diag.md:15,26,98`). Declared: **improves** at 60% or below; **no effect** at 80% or above; between is partial.
- **S2:** family-glitch Medicaid overshoot, model count. OFF +0.47M against CBO 58313 +0.1M (4.7x; PROGRESS_PLAN D36r). Declared: **improves** at +0.30M or below (3x CBO); **no effect** at +0.42M or above.
- **S3 (ePTC family gain, informational):** D36r reports about 80% of the ePTC family Medicaid gain from ECD1 outflows (PROGRESS_PLAN D36r). Declared: improves at 55% or below. Computed only if S1 and S2 are run.
Note: the reporting convention is unchanged, so the "artifact" (a D child leaving ECD is tallied ESI to Medicaid, `p3_pubchild_diag.md:15`) shrinks only if ECD1 mass shrinks; the reporting-convention fix (any-source, D36r) is separate.

## 6. Why a random-half holdout is not useful
The calibration is an exact fit of aggregate cell totals with one pooled g (and at most one more constant), so there is nothing to overfit and a holdout would only measure sampling noise. The question is identification, not out-of-sample fit: both halves carry the same fixed-seed Medicaid imputation draws (`base_file/R/09_medicaid_adjust.R:25-27`), and in S_M the holdout HIUs are still conditioned on the outcome. A random split would pass for the same reason arm 2 passes.

## 7. Order of runs and reporting
Arms 0 to 4 and the gate chain first (OFF identity), then S1 to S3 for arms 1, 3 and 4 only. Report old next to new, list surprises unsmoothed, no refit. Result language: calibration device, not behavioral evidence, until D37b/v5.

---

# v3 addendum (2026-11-29, still BEFORE any T3d run; the v3 text above is unchanged and this addendum governs where it differs)

Reviewer verdict on v3: OK TO RUN after this addendum. Base git hash: **cc026a6** (T3d design v1-v3 commit).

## Criteria, restated or added
1. **A.1 restated against arm 0.** The ratio P(ECD1 | mcd_only) / P(ECD1 | dual_obs) must be **lower in arm 3 than in arm 0** (not "lower in mcd_only than in dual_obs" as a level). A.2 is unchanged. A passes only if A.1 and A.2 pass.
2. **B.1** (v3's B, unchanged): in arm 4, P(ECD1 | mcd_only) at most 0.8 times its arm 0 value. **B.2 (new): B must be a reallocation, not a general fall in ECD1:** P(ECD1 | dual_obs) in arm 4 is **not below** arm 0, OR the mcd_only/dual_obs ratio in arm 4 is at most 0.8 times the arm 0 ratio. **B passes only if B.1 and B.2 both pass.** The test and the arms runner print, per arm, the aggregate D target (D persons under the observed alternatives, the fitted quantity), predicted D persons, and D under the observed alternatives.
3. **Sign of g_dual in arm 1 is unknown, and the sign is printed.** v3's expected positive sign is withdrawn: the target counts D only under each HIU's observed alternative, so it excludes dual children in HIUs observed on EPO1, SPO1 or PUB, and its size relative to predicted D (4.79M, `p3_pubchild_diag.md:37`) is not printed anywhere (not found).

## Convergence and tuning (declared, not tuned after the fact)
4. In arm 4 the Newton step uses `d_nbar` and `d_Wcell`, and the by-type steps use `nbar` and `Wcell`, all computed with D counted as ESI, while the shifter applies the MCD delta to D children (a Jacobian mismatch). The existing guard stops with "Calibration did not converge" after `maxit` iterations; **a non-convergence is reported as a result, never silently tuned**. `fam_ecd_damp` stays 0.5 and is **not changed after any criterion is seen**; any damping change would be a new dated addendum, applied to all arms, before the rerun.

## Reading of S1 to S3
5. S1 to S3 are read **for arm 4 only to judge D37a**, and only if B.1 and B.2 pass. S1/S2 for arms 1 and 3 are reported, not graded as closing. S2 points at a CBO number already seen (+0.1M for the family glitch, 58313; D28): it is **supportive, never decisive**. The thresholds in v3 section 5 stand.

## Provenance (git hash and file hashes at the time of writing)
Base commit **cc026a6**. sha256 of the draft files (`/private/tmp/claude-501/t3d_draft/`, `hashes.sha256`):
- `apply_patch_v3.py` da890722c9514e08716af6900b375579833b9276627017a7f9c4bd434e03661e
- `tests/test_ecd_shifter.R` 3af1f24202556186894e1aa08777aecaaf6dbffef154b0855f5e1e8f48c62206
- `analysis/p4_t3d_arms.R` 05918ffef014609cf3ef8423a760244db8efbda5a1f4c69cda98a938f8c665ff
- `analysis/p4_t3d_soft.R` 189f5c4f22f104d5dd568e56e0ec0e818f87739d3bf0848a29414246ed21b026
A change to any of these after this addendum needs a new dated addendum with new hashes.

---

# v3 addendum 2 (2026-11-29; written BEFORE any criterion output exists; the v3 text and addendum 1 are unchanged)

Code base: branch `p4-t3d`, code commit `19fb918` (patch sha256 da890722c9514e08716af6900b375579833b9276627017a7f9c4bd434e03661e). The changes below are drafted in the working tree, **not committed and not run**.

## What happened (no criterion has been seen)
The first run (test, then a scratch convergence diagnostic) produced no criterion output for any arm: the test stopped in Part 2 before the criteria block, and `p4_t3d_arms.R` and `p4_t3d_soft.R` were not run. Facts observed, none of them a criterion: arms OFF, g_dual only, segment and covariate calibrated and converged (688, 690, 615, 602 iterations); 854 HIUs observed on ECD; 3.84M dual persons under the observed alternatives; segment sizes and observed EPO shares (S_M 12.95M HIU-equivalents, 0.601; S_C 23.00M, 0.449). Arm B (`dtype = "mcd"`, as specified) **did not converge**: max |log ratio| stuck at 4.25e-02 at iterations 2000, 4000 and 6000, entirely in the MCD type target (log `choice_model/output/p4_t3d_convdiag_2026-11-29.log`). Arm B as specified is recorded as **"did not converge"** and stays in every table; it is not tuned.

## Decisions (made before any criterion, in response to a declared mismatch)
1. **Each arm is wrapped in `tryCatch` and saved on its own** in `p4_t3d_arms.R` (`p4_t3d_arm_<arm>_<date>.rds`) and `p4_t3d_soft.R` (S1/S2 and S3), so one failing arm cannot kill the others. A failed arm prints "DID NOT CONVERGE / FAILED (reported, not tuned)" and its criteria print "NOT EVALUABLE". The OFF arm failing still stops the soft script.
2. **New arm B' = arm B plus `fam_ecd_newton = "consistent"`.** This is a **fix of a Jacobian mismatch that addendum 1 (item 4) declared before any run**, decided before any criterion was seen. Under `dtype = "mcd"` the shifter counts a D child as a Medicaid member, but the Newton step for the type deltas used nbar and the predicted share with the D child counted as ESI. With "consistent": (i) nbar for ESI and MCD is computed from the observed-alternative weights with D persons moved from the ESI count to the MCD count (`R/09_family_calibrate.R`, new block after the dual setup); (ii) the predicted share in the step denominator, `pred / Wcell`, uses the shifter-typed prediction (ESI minus D persons, MCD plus D persons); Wcell itself is the HIU weight per cell and does not involve member types, so it is unchanged. Residuals and targets stay in the reporting types (D = ESI), so what is calibrated and reported is unchanged; only the step size changes. **Damping stays 0.5** and is not changed. `fam_ecd_newton` defaults to `"as_reported"`, where the arithmetic is identical to the committed code (the step share is the same variable), so arm B and all OFF paths are unchanged.
3. **Criteria for B' are B.1 and B.2 exactly as in addendum 1**, with the same arm 0 reference; S1 to S3 are read for B' under the same rule (arm 4 B' only, only if B.1 and B.2 pass, S2 supportive and never decisive). If B' also fails to converge, that is reported as "did not converge" and D37a is not closed through B. A pass or failure of B' is not a pass of B as specified; the table shows both.
4. **The test (code gate) uses B' for its structural arm**, since a non-converging arm cannot serve a code gate; B as specified is in the arms runner and recorded there.
5. No other criterion, threshold or damping changes. If B' fails and a further step change is proposed, it needs a new dated addendum before the rerun, applied to all arms.

## Provenance (working-tree hashes, sha256, after the addendum-2 edits)
- `choice_model/tests/test_ecd_shifter.R` ad896ec7be801bb18282a3c8fc22225259274e0c8f55a926d0549d42b2c50cd0
- `choice_model/analysis/p4_t3d_arms.R` 2036433010546ef5e9c4bbc311feb4caae810815661a8af2d5515dce07cbfae4
- `choice_model/analysis/p4_t3d_soft.R` 4d449a01aa6f21f79c714b9aa91a9f24a1f3d76a6275522abacfbe426c25dad0
- `choice_model/R/09_family_calibrate.R` aa7ab21a94c9d5247fbadf5bd3921c1e0ebff53660999e6db30301b47212820f
- `choice_model/R/00_params.R` 06966db5baaf47310f8189cf205cdd1fa600edcd2f4e29c80a8d0bea20029256
- `choice_model/tests/test_params.R` 80d8d0900ed114424dd02846105583140811b6786a3b0cb11e1720ab986f3746
(also `/private/tmp/claude-501/t3d_draft/hashes_addendum2.sha256`). Syntax was checked only by a crude bracket-balance pass (no R process was run); a parse check is still to be done.

---

# v3 addendum 2b (2026-11-29; after reviewer OK on addendum 2; still BEFORE any criterion output)

1. **B and B' solve the same equations.** Same shifter typing (D child as MCD), same targets, same stopping rule, all in the reporting types; only the iteration path (step size) differs. A converged B' therefore IS the arm-B model. Declared now, blind: **a B' pass COUNTS toward "T3d closes D37a", labeled "after a declared solver fix"** (the label travels with the result; the closing rule of addendum 1 is otherwise unchanged).
2. **B' may not cure the non-convergence** (the stuck value was identical at iterations 2000, 4000 and 6000, which suggests a 2-cycle). A criterion-free diagnostic is added to `calibrate_member_shifters` and printed in the failure message when any calibration does not converge: the MCD log residual by cell at the last two iterations, with FLIP marked where the sign changes (sign flip = cycle). It does not alter the iteration. **The only further fix allowed is per-type step damping, by a new dated addendum, applied to ALL arms, before the rerun.**
3. **Convergence diagnostic script recorded and committed:** `choice_model/analysis/scratch_p4_t3d_convdiag.R` (copy of the scratch script that produced `choice_model/output/p4_t3d_convdiag_2026-11-29.log`; criterion-free, five arms with trace). sha256 2e2c84eba5feb8abb487f9ec8117a297620897b620ae85bc04456826a54c5dc7.
4. `fam_ecd_newton` is in `new_fields` of `choice_model/tests/test_params.R` (line 48).
5. **Hashes superseding addendum 2's list** (sha256, working tree at commit time): `R/09_family_calibrate.R` 26714a2d512f6f25f646ebb04cca1dc1e21354aaef178524946afe3dbb8c499e (adds the diagnostic); the other five files are unchanged from addendum 2 (`tests/test_ecd_shifter.R` ad896ec7..., `analysis/p4_t3d_arms.R` 2036433010..., `analysis/p4_t3d_soft.R` 4d449a01..., `R/00_params.R` 06966db5..., `tests/test_params.R` 80d8d090...). Parse check: all touched files parse (`Rscript -e 'parse(f)'`).
Run order: `test_ecd_shifter.R`, `p4_t3d_arms.R`, `p4_t3d_soft.R` (no `--s3`), one R process at a time; gates afterwards, run by the lead.
