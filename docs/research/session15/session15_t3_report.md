# Session 15, task t3: two more held-out CBO scores (family glitch, applicable-percentage indexing) and housekeeping

Agent: t3. No git operations. No edits to PROGRESS_PLAN.md, timeline.md, README.md. Defaults unchanged, nothing refit (the 2021-form refit below is a report only).

## 1. What I did and why

Goal: test the replica against two CBO scores it was never fitted to, using the session 14 defaults (beta 1.05e-3, theta 0.030, kappa 2.45e-4, base file v4, spend_scale 1/1.1253).

* **(a) Family glitch (CBO 58313, Table 4).** Mirror image: the fix is current law in the replica, so the scenario is "glitch rule (baseline) -> fix (policy)". I added a switch for the pre-2023 rule, calibrated the glitch baseline to the same observed 2026 coverage (shifters re-fit under the glitch rule, same targets), then recomputed family credit eligibility under the fix with the glitch-calibrated shifters. Offer response via a two-world version of `eo_scenario()` (the shared one assumes the same `F` in both worlds; I copied its loop into the new script rather than editing shared code). I also ran the reverse direction as a sensitivity (glitch re-imposed on the fix-calibrated base, sign flipped).
* **(b) Premium adjustment methodology (CBO 61734).** Scenario "June 2025 rule nullified": applicable percentages, the below-133% flat rate and the employer affordability threshold scaled by the premium-index ratio; variant B also scales plan out-of-pocket maximums. The baseline is the enacted rule (2026 current law, observed). Shifters are the base year's.

### Parameter check for (b) (the statutory formula and CMS 2026 parameters, checked on the web and in CBO's text)

* CMS guidance of 8 Oct 2024: premium adjustment percentage (PAP) for 2026 = **1.6002042901** (NHEA employer-sponsored premium per enrollee growth 2013-2025 = 60.0%). Required contribution percentage 7.70% (= 8% x 1.6002/1.6626, income growth 66.26% in that guidance). MOOP $10,150 self-only.
* June 2025 final rule (90 FR 27074): PAP **1.6726771319** (private insurance premiums ex-Medigap; CBO says +67%), MOOP **$10,600**.
* Indexing: applicable percentages and the required contribution/affordability percentage are the 2014 base percentages times (premium growth / income growth); MOOP = floor(6,350 x PAP / $50) x $50. At fixed income growth every one of them scales one-for-one with PAP. Factor f = 1.6002042901 / 1.6726771319 = **0.95667** for percentages and affordability (9.96% -> 9.53%; 2.10% -> 2.01%), and **10,150 / 10,600 = 0.95755** for MOOP. CBO's implied 1.60/1.67 = 0.958 matches. I did not find the June 2025 rule's exact income-growth figure, so the percentage factor rests on "income growth unchanged by the rule", which is how the rule is described.

## 2. Code changes (shared code, minimal, switch default OFF)

* `choice_model/R/00_params.R`: new `cm_params()` field `family_glitch = Sys.getenv("HISIM_FAMILY_GLITCH", "0")` (one hunk, before `calib_tol`).
* `choice_model/R/07_family_data.R`, `fm_ptc_eligibility()`: with `HISIM_FAMILY_GLITCH=1` the family offer firewall uses the worker's self-only contribution (`affordable_family := self_aff1 | self_aff2`); `=2` additionally lets the firewall bind families that report subsidized coverage (`ptc_reporter` override off). Default off: `rep_ok` is `hiu$ptc_reporter`, so the logic is unchanged.
* **Identity check (mandatory), passed:** `git archive HEAD choice_model/R` taken before edits, then `Rscript choice_model/tests/check_defaults_identity.R <ref>/choice_model/R new` -> IDENTICAL (|dR| 0 and |dP| 0 for current law and enhanced, factors 1 and 0.95; wall 5 min 31 s). `Rscript choice_model/tests/test_core.R` -> "All tests passed".
* Note: other agents had uncommitted edits in `00_params.R`, `01_plan_design.R`, `03_singles_data.R`, `04_utility.R`, `08_family_utility.R`, `10_premium_loop.R` while I worked. The identity check ran on the shared working tree at that moment; all their switches default OFF, so identity includes their hunks.

## 3. Results

Units: millions of people; dollars in billions per year, 2026 base-year dollars. CSVs: `choice_model/output/s15_t3_family_glitch_20261126_202654.csv`, `s15_t3_premium_index_20261126_204413.csv`.

### 3a. Family glitch fix, model vs CBO 58313

The PTC outlay here includes the "worker on self-only employer plan, rest of family on the marketplace" alternatives (SM1/SM2), which `proj_ptc()` omits and which are the main channel of this policy (a first run with `proj_ptc()` showed only $0.9B of outlay change and was discarded; see run 2 in section 5).

| Row | Uninsured | Nongroup (mkt + outside) | Employer | Medicaid/CHIP | Benchmark | PTC outlay change, $B/yr |
|---|---|---|---|---|---|---|
| **CBO 58313** (avg 2023-2032) | -0.4 | +0.9 | -0.6 | +0.1 | n/a | outlays +43.7/11 FY = about 4.0 avg; $4.3-5.6B in FY2023-32; deficit +33.6 total |
| Mode 1, static (phi = 1) | -0.87 | +1.14 | -0.75 | +0.47 | 0 | 9.3 |
| Mode 1, household-only, premium loop | -0.86 | +1.10 | -0.72 | +0.48 | +0.65% | 10.3 |
| **Mode 1, with permanent offer response** | **-0.84** | **+1.12** (mkt +1.21, outside -0.09) | **-0.77** | **+0.48** | +0.62% | **10.3** (offers lost 0.075M of holders) |
| Mode 1, reverse direction (glitch imposed on fix-calibrated base, sign flipped) | -0.73 | +0.90 | -0.53 | +0.36 | n/a | 8.4 |
| Mode 2 (firewall also binds reporters), household-only | -1.92 | +3.29 | -2.24 | +0.88 | +0.10% | 27.3 |
| Mode 2, with offers | -1.90 | +3.31 | -2.28 | +0.88 | +0.10% | 27.3 |

Persons newly credit-eligible under the fix: 3.08M (mode 1; eligible persons 14.25M glitch vs 17.34M fix) and 6.58M (mode 2). Base-year R0: fix-calibrated 1.0347, glitch-calibrated 1.0240 (mode 1) and 1.0077 (mode 2). The premium effect is small and positive (+0.6%): the newly insured families are a bit sicker than the pool.

**Reading.** Mode 1 (the faithful reading: observed reporters keep their credit) reproduces CBO's signs and the orders of magnitude on coverage: nongroup +1.1M vs +0.9M, uninsured -0.84M vs -0.4M, employer -0.77M vs -0.6M. Household-only and offers give almost the same answer (offers lost: 0.07M), so CBO's silence on offers does not matter here. Mode 2 is 3x too large and is rejected as a reading of CBO's world.

**Misses, diagnosed (not fixed, per the task):**
1. **Cost is about 2.5x too high** ($10.3B vs about $4.0-4.6B outlays in 2026-level years). Candidate causes, none separated: (i) the 2026 price level (CBO's 2022 benchmark premiums were roughly 25-30% lower, which alone brings the model to about $8B); (ii) the base-year marketplace credit total ($100B) is high relative to CBO's post-expiration baseline (the cost-match task, t2, is working on that); (iii) the credit for new enrollees is the full 2026 benchmark gap, no 2022 income distribution. The revenue offset (CBO +$10.1B from lost employer exclusion) is NOT modeled, so the model's deficit effect would be smaller than its outlay effect by roughly $1B/yr, still far above CBO's $3.4-4.4B/yr.
2. **Medicaid/CHIP +0.48M vs +0.1M.** Not decomposed; the family GNL puts children and adults on separate coverage types, and the family-level eligibility change moves some mixed Medicaid/marketplace families. A decomposition by alternative (`PUB`, SMk) is open.
3. **Uninsured -0.84M vs -0.4M** is the same over-response in the uninsured margin (CBO's estimate is for a proposed rule in 2022; the replica's 2026 population has far more people with employer offers priced at the 2026 self-only/family contributions, 1,530 / 7,260, which put more families in the glitch band).
4. Vintage and population: 2022 baseline (before the Inflation Reduction Act), the proposed rule (87 FR 20354; the final rule of Oct 2022 keeps the same self-only/family logic, I did not compare detail), average over 2023-2032, 2022 premiums. The subsidy regime matches (original ACA schedule).

### 3b. Applicable-percentage indexing, model vs CBO 61734 ("Modify the Premium Adjustment Methodology": +$14.4B over FY2026-2035, +0.2M insured in 2035)

Variant A = percentages, below-133% rate and affordability threshold x 0.95667. Variant B = A plus every plan MOOP x 0.95755 (stylized: real-plan median MOOPs are mostly below the legal cap; B is an upper bound on the cost-sharing channel and is NOT my headline).

| Row | Insured | Marketplace | Outside | Medicaid | Employer | Benchmark | PTC outlay change, $B/yr | 10-yr, $B (annual x sum of premium index H, 2026-35 = 12.4) |
|---|---|---|---|---|---|---|---|---|
| **CBO 61734** | **+0.2** (2035; rounding 0.15-0.25) | | | | | | | **14.4** |
| A, static (phi = 1) | +0.30 | +0.39 | -0.01 | +0.05 | -0.13 | 0 | 3.3 | 40.8 |
| A, household-only | +0.31 | +0.38 | +0.04 | +0.05 | -0.16 | -0.52% | 2.5 | 30.9 |
| **A, with permanent offer response** | **+0.27** | +0.40 | +0.04 | +0.06 | -0.23 | -0.50% | **2.5** | **31.4** (flat x10: 25.3) |
| B, household-only | +0.86 | +0.97 | +0.07 | +0.09 | -0.27 | +1.62% | 9.4 | 117 |
| B, with offers | +0.73 | +1.03 | +0.09 | +0.11 | -0.50 | +1.72% | 9.6 | 119 |

Units whose credit-eligibility flag changes from the lower affordability threshold: 0.012M singles, 1.29M family HIU-weight. Base PTC outlay: $100B.

**Reading.** Variant A's coverage effect (+0.27-0.31M) is above CBO's 0.2M but within a factor 1.5 of it (CBO's rounding range 0.15-0.25M; the model's number is for the 2026 base year, CBO's for 2035 with a smaller baseline marketplace). The cost is **about 2x CBO's**: 10-year about $31B vs $14.4B. The cost scaling (annual 2026 change x sum of the CBO premium-growth index H) is crude: it ignores enrollment drift and that CBO's baseline marketplace shrinks after the enhanced credits expire. Variant B's large effect (+0.8M, +$9.5B/yr) is far outside CBO's number, so lowering all MOOPs by 4.2% is not what CBO scored; the cost-sharing channel is worth only the 0.2M total, if at all (CBO says the lower MOOP matters mainly through the credit; CBO also counts the employer-mandate penalty change, which the replica does not model).

**Misses, diagnosed.** (1) Mechanical credit increase is about 4.3% of enrollees' required contributions, about $2.2B/yr at the replica's contribution levels; enrollment adds $0.3-1B. CBO's $1.4B/yr (nominal, 10-year average) is about half of that, which points to a smaller baseline contribution base in CBO's post-2025 baseline (fewer enrollees, a larger share eligible for $0-premium or lower-FPL credits that the indexing does not change at the margin) and possibly to a start-date or stay effect. (2) Employer-mandate penalty revenue and OOP-limit effects are in CBO's $14.4B and not in the replica. (3) Not run: projection years for the 2035 level (the schedule factor is constant in my scenario).

## 4. Housekeeping (Task 7)

### (i) `run_singles.R` and `run_families.R` at current defaults

Both ran without errors. **Both hard-code `data/processed/base_file/asec2026_persons_v2.rds`** (the pre-CMS-calibration file), so their headline numbers are not on the v4 base the rest of the project uses; they are valid as parameter-default smoke runs only and I did not change them.

* `run_singles.R` (7 s): singles base fit exact by construction; marketplace singles 4.96M, uninsured 13.12M (v2 file); enhanced credits restored (static): uninsured -1.87M, marketplace +2.23M; marketplace +$100/month: -38.6% (semi-elasticity -3.2% per $100/yr). Log `s15_t3_run_singles.log`.
* `run_families.R` (1.4 min): 25,875 modeled multiperson HIUs, 171.6M people; credit-eligible members 14.9M with 7.4M workers barred by an affordable self-only offer; enhanced credits static: all modeled uninsured -4.53M (families -2.65M, singles -1.87M), marketplace +6.22M, employer -0.96M, Medicaid +0.43M, outside -1.16M; marketplace +$100/month for families: -16.7%. Compared with the session 8 run (`combined_eptc_response_20261125_182351.csv`): uninsured -4.07M before, -4.53M now. Log `s15_t3_run_families.log`.
* Not run through `fit_joint.R`'s premium loop; these scripts are static (no premium feedback), as their headers say.

### (ii) 2021 utility form refit on the current defaults (report only)

`HISIM_UTILITY_FORM=2021 Rscript choice_model/analysis/fit_joint.R point <beta> <theta>`, one process at a time (about 75-100 s per point). Targets: uninsured -3.6M (CBO 61734 steady state), R0 1.035. Household-only (the offer module needs dollar WTP, 2019 form only, so no kappa).

| beta | theta | R0 | Uninsured change | Marketplace change | Employer change | Benchmark |
|---|---|---|---|---|---|---|
| 27 (session 7 value) | 0.10 | 1.077 | -3.07 | +3.98 | -0.76 | -6.11% |
| 27 | 0.13 | 1.098 | -3.07 | +3.97 | -0.78 | -6.60% |
| 33 | 0.04 | 1.029 | -3.47 | +4.40 | -0.78 | -5.21% |
| 38 | 0.04 | 1.031 | -3.74 | +4.68 | -0.84 | -5.59% |
| **36** | **0.047** | **1.038** | **-3.64** | +4.58 | -0.83 | -5.66% |

Refit candidate: **beta about 36, theta about 0.045** (R0 about 1.036, uninsured about -3.6M). Session 7's (27, 0.10) no longer fits: on the real-plan, silver-loading, M4/O4 defaults it gives R0 1.077 and uninsured -3.07M. Not adopted; `beta_2021` and `un_debt_theta_2021` in `00_params.R` unchanged (D10: 2019 form stays default).

## 5. Runs (command, wall time, avoidable?)

All with `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`, from the project root, one R process of mine at a time. Wall clock as reported by the shell `date`/`time`.

| # | Command | Wall | Avoidable? |
|---|---|---|---|
| 1 | `Rscript choice_model/tests/check_defaults_identity.R <git-archive HEAD R dir> new` (20:12) | 5 min 31 s | No (mandatory). |
| 2 | `Rscript choice_model/analysis/t3_family_glitch.R` first run (20:18), killed during mode 2 at about 20:26 | about 8 min | **Yes.** Bug: I divided enrollment by 1e6 though `cm_enrollment` is already in millions (coverage printed as 1e-6), and `proj_ptc()` omits the SM alternatives (outlay change $0.9B, wrong). Fixed and rerun. |
| 3 | `Rscript choice_model/analysis/t3_family_glitch.R` (20:26-20:44) | 17 min 13 s (3 `setup_families` at about 2.5 min each under three-process load, 2 modes x 4 evaluations) | No. |
| 4 | `Rscript choice_model/analysis/t3_premium_index.R` (20:44-20:49) | 5 min 31 s | No. |
| 5 | `Rscript choice_model/tests/test_core.R` | 0.3 s | No. |
| 6 | `Rscript choice_model/run_singles.R` | 7 s | No (housekeeping). |
| 7 | `Rscript choice_model/run_families.R` | 1 min 23 s | No. |
| 8 | `HISIM_UTILITY_FORM=2021 Rscript choice_model/analysis/fit_joint.R point <b> <t>` x 5 | 75, 71, 85, 99, 101 s | One lost to a shell-quoting slip (`$pt` not split, run failed in 2 s, deleted its empty CSVs). Otherwise no. |
| - | Web lookups (CMS guidance PDF, Federal Register summaries) for the PAP values | n/a | No. |

## 6. Decisions (for "DECIDED (AI, delegated)") and changes in empirical meaning

1. **Glitch baseline and direction.** The baseline world is the glitch rule, calibrated to the observed 2026 coverage; the scenario is the fix. Reason: CBO's scenario is glitch -> fix, and the offer module can only lower offers (drop probability is `max(0, 1 - P1/P0)`), so the fix must be the policy. This **changes empirical meaning** relative to the current-law replica: the baseline claims observed 2026 coverage would hold under the glitch rule. The reverse-direction sensitivity (fix-calibrated base, glitch imposed) gives smaller effects (nongroup +0.90, employer -0.53, uninsured -0.73, outlays $8.4B), so the reading depends on the baseline by about 20%.
2. **Reporters keep the credit (mode 1) as the primary glitch reading**; mode 2 is rejected (3x CBO). Flag: the `ptc_reporters_eligible` override is an observation of 2026 enrollees under the fix.
3. **Two-world offer loop written in the analysis scripts** (copy of `eo_scenario()` with separate `F`/`S`/`prm` per world), not in shared code.
4. **PTC outlay measure**: own `ptc_total()` including SM1/SM2 alternatives; dropped-offer states' larger credits are not separately counted (small: 0.07M offers lost in the glitch run).
5. **Premium index factors**: percentages and affordability x 1.6002042901/1.6726771319 (income growth held fixed), MOOP x 10,150/10,600. Variant A (no MOOP change) is the headline; B is an upper bound because it scales all plan MOOPs, including those already below the legal cap.
6. **Ten-year scaling**: annual 2026 change x sum of CBO premium-growth index H over 2026-2035 (12.4), with flat x10 shown. Crude; flagged.
7. `add()` in both scripts compares the scenario with the base evaluation `b` (silver-only loading anchor), as `validate.R` does.
8. 2021 refit points reported, defaults not changed.

## 7. Files

New: `choice_model/analysis/t3_family_glitch.R`, `choice_model/analysis/t3_premium_index.R`; outputs `choice_model/output/s15_t3_family_glitch_20261126_202654.csv`, `s15_t3_premium_index_20261126_204413.csv`, logs `s15_t3_family_glitch_run.log`, `s15_t3_premium_index_run.log`, `s15_t3_glitch_progress.txt`, `s15_t3_index_progress.txt`, `s15_t3_test_core.log`, `s15_t3_run_singles.log`, `s15_t3_run_families.log`, `s15_t3_fit_u2021.log`, `fit_joint_progress_s15_t3_u2021.txt`, `fit_joint_point_u2021_20261126_*.csv` (5), the housekeeping CSVs stamped 20261126_205011 and 20261126_205022 (`singles_*`, `families_*`, `combined_eptc_response_*`) and `data/processed/choice_model/singles_model_20261126_205011.rds` from `run_singles.R`.
Changed (shared): `choice_model/R/00_params.R` (one new field), `choice_model/R/07_family_data.R` (switch hunk in `fm_ptc_eligibility()`).

Reproduce:
```
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/t3_family_glitch.R     # about 17 min
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/t3_premium_index.R     # about 6 min
HISIM_FAMILY_GLITCH=1 ...   # switch for any script (default 0)
```

## 8. Still open

* Cost miss for the glitch (2.5x) and indexing (2x): decompose by price level (rescale 2022 benchmark), by enrollee income mix, and add the employer-exclusion revenue offset; projection years for the 2035 level of the indexing score.
* Medicaid/CHIP +0.48M vs +0.1M in the glitch: decompose by family alternative.
* Final-rule vs proposed-rule detail for 58313: not checked beyond the same self-only/family logic.
* Income growth in the June 2025 rule's PAP calculation was not checked; the percentage factor assumes it is unchanged.
* `run_singles.R` and `run_families.R` still point at the v2 base file; update when convenient (not changed by me).
* The 2021 refit candidate (beta 36, theta 0.045) is untested on 60437/S.3385 compositions and has no offer module.
