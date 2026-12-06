# Session 15, task t4: full PTC outlays (part A) and transition layer (part B)

All R runs: one process at a time, `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`, project root. Nothing committed; PROGRESS_PLAN.md, timeline.md and README.md untouched.

## 1. What I did and why

**Part A.** The task-2 report found that `proj_ptc()` leaves out the worker-ESI plus family-marketplace (SMk) credits and the dropped-offer states, understating the enhanced-credit change by about 26%. I added `proj_ptc_full()` in a new file (`choice_model/R/14_ptc_full.R`; it is the task-2 decomposition as a function) and a switch in `run_projection.R`: `HISIM_PROJ_PTC_FULL=1` adds measures `ptc_full_outlay_nominal_b`, `d_ptc_full_nominal_b` (and 2026-income-unit versions) to the output. `proj_ptc()` and every existing measure are untouched; with the switch off the output has exactly the old rows.
Check: 2026 `d_ptc_full_nominal_b` = **$49.77B** (task 2: $49.8B); full baseline outlay $100.42B (task 2: $100.4B); the old `d_ptc_nominal_b` still $36.96B and baseline $89.13B.

**Part B.** Transition layer for temporary and newly enacted policies, `choice_model/R/15_transition.R`, switch `HISIM_TRANSITION=1` (`cm_params()$transition`, default OFF; `trans_lambda_cov`, `trans_lambda_prem` fields). It is a reduced-form filter on the static (steady-state) projection outputs, not a new behavioral model: with the switch off, `transition_apply()` returns the static path unchanged and no other code calls it. Mechanics (full text in the file header):
1. Premiums set a year ahead: b(t) = b(t-1) + lambda_p (b_ss(t) - b(t-1)); b(2026) = phi_2026 x b_ss(2026) (phi 0 for S.3385 and H.R. 1834, whose 2026 premiums CBO says were already set; 0.32 = 2.4/7.6 for 61734).
2. Coverage target at realized premiums: T = D_fix + phi (D_ss - D_fix), phi = b/b_ss. D_fix is the insured effect with premiums held at baseline (new model output, `HISIM_PROJ_FIXPREM=1`).
3. Enrollment inertia: X(t) = X(t-1) + lambda_c (T(t) - X(t-1)), X(2025) = 0, T = 0 after expiry (same speed for entry and for decay). 2026: X = v x lambda_c x T, v a timing input.
4. Cost: c = c_ss x (w_inc + (1 - w_inc) X/D_ss), w_inc = 0.13 (incumbent share of the credit change, task 2). After expiry 0. Fiscal conversion FY(t) = 0.75 CY(t) + 0.25 CY(t-1).

**Parameter discipline.** Two fitted parameters, both on S.3385 only (grid search, 2027-2029 insured levels and the premium shape relative to the 2028 peak): **lambda_c = 0.72, lambda_p = 0.61** (insured: profile is flat in lambda_p 0.52-0.69; lambda_c 0.71-0.74 within 0.01 of the best objective). **Held out: 61734** (no refit; v = 1, phi_2026 = 0.32 from CBO's text) and H.R. 1834 (same lambda). Timing inputs, not parameters: v for S.3385 = 0.136 and for H.R. 1834 = 0.034 are set so that 2026 equals CBO's own 2026 (0.4M, 0.1M), so **2026 is an input for those two policies, not a prediction**. Defaults in `cm_params()` are 0.70/0.70 placeholders; **I did not set them to the fit** (see section 4, decision 6).
Judgment labels: the functional form (one-pole filters, same speed in and out, T = 0 after expiry) is my judgment; CBO gives only the statements quoted in the file header.

## 2. Runs (for the timeline log)

| Run | Command | Start - end | Wall | Avoidable? |
|---|---|---|---|---|
| 2026 verification | `HISIM_OFFERS=1 HISIM_PROJ_PTC_FULL=1 HISIM_PROJ_FIXPREM=1 Rscript choice_model/run_projection.R aligned 2026 baseline,perm_offers,s3385_offers s15t4a` | 20:55:26 - 20:59:42 | 4.3 min (96 s setup) | No |
| Projection 2027-2035 | same, `aligned 2027:2035 ... s15t4b` | 21:00:01 - 21:21:44 | 21.7 min (1.6-4.2 min per year; 2027-28 include both offer scenarios) | No |
| Layer fit and tables | `Rscript choice_model/analysis/t4_transition.R choice_model/output/projection_aligned_s15t4a.csv choice_model/output/projection_aligned_s15t4b.csv` | 21:21:57 | seconds | - |
| Identity check | `Rscript choice_model/tests/check_defaults_identity.R <ref> new`, reference = `git archive HEAD choice_model/R` taken before my edits (`.../scratchpad/ref_t4/choice_model/R`) | 21:22:19 - 21:25:19 | 3.0 min | No |
| `test_core.R`, `test_transition.R` | `Rscript choice_model/tests/test_core.R`; `Rscript choice_model/tests/test_transition.R` | 21:25:28 | seconds | - |
| Sensitivity (not a fit) | `Rscript choice_model/analysis/t4_sensitivity.R` | after tests | seconds | - |

Other agents' R processes ran at the same time (two Rscripts in the process list); mine was always alone. The permanent extension and S.3385 projection ran with `HISIM_OFFERS=1` (permanent kappa 2.45e-4, temporary 9.75e-5, session 14 defaults, M4 and O4 on). Projection 2029+ for S.3385 was not run (current law, static effect 0).

## 3. Results

### 3a. Part A: complete PTC outlay change, calendar year, nominal $B (`s15_t4_ptc_paths_20261126_212157.csv`)

| Year | Permanent: old `proj_ptc` | Permanent: full | S.3385: old | S.3385: full |
|---|---|---|---|---|
| 2026 | 36.96 | **49.77** | 35.34 | 44.11 |
| 2027 | 36.23 | 47.34 | 34.86 | 42.67 |
| 2028 | 37.33 | 48.61 | 35.94 | 43.84 |
| 2029 | 39.79 | 51.98 | 0 | 0 |
| 2030 | 42.71 | 55.94 | | |
| 2031 | 45.93 | 60.48 | | |
| 2032 | 48.87 | 64.52 | | |
| 2033 | 51.69 | 68.55 | | |
| 2034 | 55.37 | 73.43 | | |
| 2035 | 58.07 | 77.55 | | |
| Sum 2026-2035 (CY) | 453.0 | **598.2** | 106.1 | **130.6** |
| Sum, FY-converted 2026-2035 | 438.4 | **578.8** | 106.1 | 130.6 |

Full / old ratio: 1.35 in 2026, 1.31-1.34 later (the 26% understatement is stable across years, so task 2's rough scaling of 1.347 was about right).

**Versus CBO (static, no transition):**

| | Model full, FY-converted decade | CBO deficit effect (FY2026-35) | CBO outlays | CBO gross-PTC proxy |
|---|---|---|---|---|
| 61734 permanent | 578.8 | 349.8 | 295.7 | about 434 (deficit x 1.24) |
| S.3385 | 130.6 | 82.9 | 64.8 | about 103 |
| H.R. 1834 (deficit) | 130.6 (same static model) | 80.6 | 63.1 | about 100 |

Flags on this comparison (all matter):
- **Outlays vs revenues.** CBO's table splits the change into outlays (refundable part, plus Medicaid and other lines) and lower revenues (nonrefundable part, employer compensation shifting, offsets); the deficit nets everything. The model's number is gross credit dollars, which has no one-to-one CBO line. The "gross-PTC proxy" multiplies CBO's deficit by 1.24 = $415B PTC / $335B deficit from the 60437 letter (a different vintage and policy; a stated approximation, not a CBO number for 61734 or S.3385).
- **Calendar vs fiscal year.** The model is calendar year (plan year). FY(t) = 0.75 CY(t) + 0.25 CY(t-1) is my approximation of advance-payment timing (Oct-Dec payments fall in the next FY); reconciliation at filing (the following spring) is not modeled, which matters for the FY2029 residual of S.3385 (CBO deficit +$6.3B in FY2029 although outlays are -$2.8B). The FY-converted decade sum omits a quarter of 2035 (the tail lands in FY2036).
- **Level.** On the proxy the model is 33% above CBO for 61734 and 27% for S.3385, consistent with task 2's +31% base-year overshoot (average credit per new enrollee too high, above 400% FPL especially). The old `proj_ptc` decade sum (438) looks close to the proxy (434) only because its omissions offset the overshoot: **the earlier near-agreement was accidental.**
- **Shape.** CBO's 61734 deficit rises 31.9 (FY2027) to 43.9 (FY2035), +38%; model full FY outlay 47.9 to 76.5, +60%. The model's credit change grows faster than CBO's, driven by premium growth H in a static benefit schedule and a baseline that loses marketplace enrollment in 2027 (aligned MKT 15.1M to 11.4M) then recovers.
- Insured effects in the same runs (static): permanent +3.41, +3.42, +3.40, +3.50, +3.55, +3.62, +3.69, +3.75, +3.79, +3.81M (2026-2035); S.3385 +4.04, +4.09, +4.09M (2026-2028). Benchmark: permanent -4.9% in 2026, -7.5 to -8.2% in 2027-2029, -7.1 to -7.5% later; S.3385 -5.6, -8.1, -8.8%.

### 3b. Part B: transition layer vs CBO (`s15_t4_transition_paths_20261126_212157.csv`)

Insured effect, millions. S.3385 and H.R. 1834 are the fit sample (2027-2029); 61734 is held out.

| Year | S.3385 static | S.3385 layer | CBO | H.R. 1834 layer | CBO | 61734 static | 61734 layer (held out) | CBO |
|---|---|---|---|---|---|---|---|---|
| 2026 | 4.04 | 0.40 (input) | 0.4 | 0.10 (input) | 0.1 | 3.41 | **2.49** | 2.0 |
| 2027 | 4.09 | 3.06 | 3.0 | 2.98 | 3.0 | 3.42 | 3.17 | 3.5 |
| 2028 | 4.09 | 3.81 | 4.0 | 3.79 | 4.0 | 3.40 | 3.34 | 3.7 |
| 2029 | 0 | 1.07 | 1.1 | 1.06 | 1.1 | 3.50 | 3.46 | 3.6 |
| 2030 | 0 | 0.30 | n/a | 0.30 | n/a | 3.55 | 3.53 | 3.6 |
| 2031 | | | | | | 3.62 | 3.60 | 3.5 |
| 2032 | | | | | | 3.69 | 3.66 | 3.6 |
| 2033 | | | | | | 3.75 | 3.73 | 3.7 |
| 2034 | | | | | | 3.79 | 3.77 | 3.8 |
| 2035 | | | | | | 3.81 | 3.80 | 3.8 |

Mean absolute error vs CBO: S.3385 2026-2029, layer 0.07M vs static 1.48M (in sample; 2026 is an input). **61734 2026-2035, layer 0.16M vs static 0.22M (held out): a modest improvement, and mixed by year.** The layer improves 2026 (2.49 vs 3.41 against 2.0) but still overshoots it by 0.49M, and it undershoots 2027-2029 by 0.2-0.4M (CBO jumps from 2.0 to 3.5 in one year; the layer gets to 3.17).

Sensitivity, not a fit and not used (`analysis/t4_sensitivity.R`, `s15_t4_sensitivity.log`): fitting lambda_c to 61734's own path gives 0.69, close to the S.3385 value 0.72, so the adjustment speed is consistent across the two policies and the held-out misses come mostly from the model's static levels (3.4 flat vs CBO's 3.5-3.8 rising) and from the 2026 timing, not from the speed. 2026 for 61734 would match CBO with v = 0.8 (X 2.0); v = 1 is the "enacted before open enrollment" reading.

Benchmark premium effect, %:

| Year | S.3385 static | layer | CBO | 61734 static | layer (held out) | CBO |
|---|---|---|---|---|---|---|
| 2026 | -5.57 | 0 (input) | 0 | -4.87 | -1.56 | -2.4 |
| 2027 | -8.15 | -4.97 | -5.7 | -7.51 | -5.19 | -7.6 |
| 2028 | -8.81 | -7.31 | -9.0 | -8.17 | -7.00 | -7.6 |
| 2029 | 0 | -2.85 | -3.3 | -8.07 | -7.65 | -7.6 |
| 2030+ | | | | -7.50 to -7.06 | -7.56 to -7.12 | -7.6 |

The layer's S.3385 premium path has the right shape (peak in 2028, persistence in 2029) but a smaller level because the static premium effect is itself smaller than CBO's (-8.8 vs -9.0 in 2028, and the pre-existing gap in 2027, -8.1 vs -5.7 pre-lag). For 61734 the premium lag costs 2027-2028 (-5.2, -7.0 vs CBO's -7.6 flat): CBO assumes insurers price the permanent policy fully from 2027, which a lag filter cannot reproduce. Held-out premium miss, flagged.

**Important finding about the mechanism.** In the model, holding premiums at baseline gives a slightly larger insured effect than letting them fall (D_fix 3.49 vs D_ss 3.41 in 2026; 4.07 vs 4.04 for S.3385; the difference is -0.03 to -0.23M later). The premium decline does not add coverage here, so the premium-lag channel (step 2) barely moves coverage (phi multiplies a small, negative gap). Coverage dynamics in the layer are carried by inertia (lambda_c) and the 2026 timing input; the premium path matters for the benchmark comparison and nothing else. CBO's premium story (healthier pool, lower premiums, more enrollment) is not visible in this model's coverage effect.

Cost (FY, $B; model layer vs CBO deficit; model is gross credits, see 3a flags):

| Year | S.3385 layer FY | CBO deficit | H.R. 1834 layer FY | CBO deficit |
|---|---|---|---|---|
| 2026 | 7.2 | 16.8 | 5.0 | 13.1 |
| 2027 | 27.4 | 30.4 | 26.1 | 31.8 |
| 2028 | 39.2 | 29.6 | 38.9 | 29.5 |
| 2029 | 10.3 | 6.3 | 10.2 | 6.3 |
| 2026-2035 sum | **84.0** | **82.9** | **80.2** | **80.6** |
| Static sum, no layer | 130.6 | | 130.6 | |

61734 permanent decade, layer: 561.0 vs static 578.8 vs CBO deficit 349.8 (the layer only trims the 2026-2027 ramp).
**The S.3385 and H.R. 1834 decade sums match CBO within 1-2% only by coincidence**: the static model overshoots CBO by about 27-33% on the gross-credit proxy, and the layer's lost first-year cost and no post-expiry cost bring the total down, partly by errors of opposite sign (2026 too low, 2028 too high). Do not read this as a cost match. In 2026 CBO's cost ($16.8B Dec-15 enactment; $13.1B January) is 56% and 43% of steady state against 10% and 2.5% of the coverage effect: my layer cannot produce that, so something other than entrants (CBO's treatment of existing enrollees' credits in 2026, retroactivity, or the FY timing) drives CBO's first year. H.R. 1834 vs S.3385: CBO's coverage gap is 0.3M and the deficit gap $3.6B in 2026; the layer's gap is 0.3M and $2.1B.

## 4. Decisions made (for "DECIDED (AI, delegated)") and what changes empirical meaning

1. **Part A as a new function and switch, not an edit to `proj_ptc()`**. Default outputs unchanged (verified: old measures identical in the 2026 run; new measures only with `HISIM_PROJ_PTC_FULL=1`).
2. **Layer is a post-processor of static outputs**, not a re-solve of the model each year with a state variable. Reason: cheap, bit-identical when off by construction, transparent. Cost: the layer cannot change who enrolls (composition), only the headcount path; it does not feed back into premiums via the pool (premiums are filtered separately).
3. **One-pole filters, same speed for entry and exit**: judgment (S.3385's 2027 ramp implies 0.70 and its 2029 decay 0.72 independently, and 61734's own best fit is 0.69, which supports a single speed).
4. **Fit sample and hold-out**: fit lambda_c and lambda_p on S.3385 (2027-2029). Hold out 61734. H.R. 1834 is not independent (CBO's 2027+ numbers equal S.3385's); it tests only the 2026 timing input.
5. **2026 timing inputs v and phi** are CBO-derived (enactment dates, "premiums already set", 2.4/7.6) or calibrated to CBO's 2026 (S.3385, H.R. 1834). Not predictions.
6. **Defaults in `cm_params()` (0.70/0.70) are placeholders, not the fitted 0.72/0.61**, and the switch stays OFF. The lead should decide whether to set the fit (changes nothing while the switch is off). I recommend 0.72 / 0.61 with the judgment label.
7. **Cost: w_inc = 0.13 and T = 0 after expiry for cost** (no cost for retained enrollees, no reconciliation lag). Flagged above.
8. **FY conversion 0.75/0.25** (approximation, not CBO's outlay timing).
9. **Gross-PTC proxy** = CBO deficit x 1.24 (from 60437), stated approximation.

**Changes empirical meaning (flag list):**
- The layer, when ON, changes every projected year's coverage, premium and cost path of a temporary or newly enacted policy; with it OFF nothing changes (verified).
- A premium-lag channel exists in the layer that the model's own coverage response does not support (finding in 3b).
- 2026 coverage for S.3385 and H.R. 1834 is an input calibrated to CBO.
- T = 0 after expiry means persistence comes only from inertia; CBO's mention of "effects on enrollment and premiums persisting" is represented by lambda only.
- Part A's "full" credit outlay mixes offer states with the scenario's drop vectors and includes SMk alternatives; it changes the number reported as "PTC change", not any coverage result.
- The static model's cost overshoot (+27-33% on the proxy) is untouched by this task; the layer inherits it.

## 5. Files

Created: `choice_model/R/14_ptc_full.R`, `choice_model/R/15_transition.R`, `choice_model/analysis/t4_transition.R`, `choice_model/analysis/t4_sensitivity.R`, `choice_model/tests/test_transition.R`, this report. Outputs (all `s15_t4`): `projection_aligned_s15t4a.csv` and `s15t4b.csv` (+ `.progress`), `s15_t4_ptc_paths_20261126_212157.csv`, `s15_t4_transition_paths_20261126_212157.csv`, `s15_t4_fit_grid_20261126_212157.csv`, `s15_t4_transition_run.log`, `s15_t4_sensitivity.log`, `s15_t4_run1.log`, `s15_t4_run2.log`, `s15_t4_identity_new.log`, `s15_t4_test_core.log`, timing stubs `s15_t4_*time*.txt`.
Shared code changed (additive): `choice_model/run_projection.R` (switches `HISIM_PROJ_PTC_FULL`, `HISIM_PROJ_FIXPREM`; `pol()` gets an optional `dv` argument; the two `pol(...)` calls for offer scenarios pass `dv`), `choice_model/R/00_params.R` (one hunk before `calib_tol`: `transition`, `trans_lambda_cov`, `trans_lambda_prem`).
Checks: `check_defaults_identity.R new` against HEAD: **IDENTICAL** (all four evaluations, dR and dP exactly 0; other agents' uncommitted switch-off hunks were in the tree too). `test_core.R`: all tests passed. `test_transition.R`: all passed (switch-off identity, lambda=1 reproduces static, decay, timing).
Reproduce:
```
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 HISIM_OFFERS=1 HISIM_PROJ_PTC_FULL=1 HISIM_PROJ_FIXPREM=1 Rscript choice_model/run_projection.R aligned 2026 baseline,perm_offers,s3385_offers s15t4a
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 HISIM_OFFERS=1 HISIM_PROJ_PTC_FULL=1 HISIM_PROJ_FIXPREM=1 Rscript choice_model/run_projection.R aligned 2027:2035 baseline,perm_offers,s3385_offers s15t4b
Rscript choice_model/analysis/t4_transition.R choice_model/output/projection_aligned_s15t4a.csv choice_model/output/projection_aligned_s15t4b.csv
Rscript choice_model/tests/test_transition.R
```
The ptc and fixprem measures exist only if the projection is run with the two switches.

## 6. Still open

- The cost level: model +27-33% over CBO's gross-credit proxy (income mix of entrants, per-person credit above 400% FPL; task 2).
- CBO's 2026 cost (56% of steady state at 10% of coverage): needs CBO's treatment of existing enrollees and retroactive credits; layer cannot reproduce it.
- Premiums: CBO's 2027-2028 premium path for 61734 is flat at -7.6; the lag filter undershoots. A forward-looking premium rule for permanent policies is untested.
- The model's coverage shows no premium-decline channel (D_fix > D_ss); relation to CBO's healthier-pool mechanism unexplored.
- Static 2028-2029 gap: model S.3385 2028 insured 4.09 vs 4.0 and the layer's 3.81; the layer and the static ss are both slightly off in opposite directions.
- 61734 2026: v = 1 gives 2.49 vs CBO 2.0; the reason (enrollment before the Sept-30 plan-year start vs awareness) is not identified; only v = 0.8 matches.
- Setting `trans_lambda_*` defaults to the fit (lead's call), and whether to expose the layer in `run_projection.R` directly rather than as the post-processing script.
- README documentation (lead).
