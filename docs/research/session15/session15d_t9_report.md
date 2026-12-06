# Session 15d, task t9: joint refit of config A (vintage-scaled premiums and spending, exposed-segment calibration ON)

Agent t9. No git operations; PROGRESS_PLAN.md, timeline.md, README.md untouched; no shared model code (`choice_model/R/*.R`) changed; no default changed. Protocol: `PROGRESS_PLAN.md` section 0, "JOINT REFIT PROTOCOL (D28)". Nothing was moved from held out to fit; no parameter was added.

## 0. Verdict in five lines
1. **The four fit targets converge together.** Config A at theta 0.0528, beta 1.085e-3, permanent kappa 2.304e-4, temporary kappa 5.173e-5 gives R0 1.0352, insured +3.40M and employer -3.50M (permanent), employer -2.10M (temporary). It took 12 fitting evaluations plus one profile, about 40 min wall.
2. **The price of the joint fit:** theta rises from 0.030 to 0.0528 (the segment calibration lowers R0 and the consistent claims scaling lowers it again, so more uninsured-cost selection is needed), and the temporary kappa falls from 9.75e-5 to 5.17e-5 (the permanent/temporary ratio goes from 0.40 to 0.22). Both are movements of fitted parameters, not new parameters.
3. **Held-out scores that improved:** cost (total, /9, 1.31 to 1.03; average credit per entrant 1.48 to 1.25), benchmark premium response (-4.87 / -5.57 to -7.05 / -7.84 percent, CBO -7.6 / -9.0), family glitch (uninsured -0.29, nongroup +0.93, cost $5.1B vs CBO -0.4, +0.9, $5.1B), decade cost (1.66 to 1.31 of CBO's deficit effect), the OEP pattern correlation (0.35 / 0.41 to 0.41 / 0.51).
4. **Held-out scores that worsened:** marketplace (S.3385 5.96 to 5.72 vs CBO 6.2; permanent 6.60 to 6.34 vs 60437's 6.9), outside marketplace (-0.19 / -0.23 to +0.07 / +0.02, CBO -0.5: sign now wrong), glitch employer (-1.00 vs -0.6) and Medicaid (+0.35 vs +0.1) remain too large, entrant count under 400% FPL still 4.6M vs CBO 3.4M and above 400% 1.7M vs 3.5M.
5. **Evidence read:** this is replicate-leaning, not fork-forcing: nothing broke when the vintage, spending and segment corrections were combined, and the two biggest misses of 15/15b (cost 1.3x, premium response -4.9 vs -7.6) close to roughly the size of CBO's rounding and vintage uncertainty. What remains (outside-marketplace sign, entrant mix by income, glitch Medicaid and employer, marketplace shortfall about 0.5M) is each a specific channel the replica lacks, as in 15b. The remaining caveat: one of the improvements (cost) depends on the externally set scale 0.89, and the scale itself is a judgment (0.85 to 0.92 moves the cost ratio from 0.97 to 1.08 at /9).

## 1. What I did (goal, assumptions, approach)
- **Config A** = premium level scaled by S = 0.89 (CBO June 2024 vintage rule from t8b; set externally, not fitted); `HISIM_SPEND_SCALE = (1/1.1253) x S = 0.790900` (analysis configuration, **flag: not a default change**; D1 stands); `HISIM_FAM_SEGMENT=1`; generosity OFF; everything else at current defaults.
- **Scaling mechanism (new, no shared script edited).** `choice_model/analysis/t9_prelude.R` masks `readRDS()` in the global environment: any loaded data frame with a `pe_slcsp_tu` column gets it multiplied by `HISIM_PREM_SCALE` (same device as `t8b_prem_scale.R`; contributions are not scaled). It also masks `source()` to wrap `cm_params()` with optional overrides `T9_BETA`, `T9_THETA`, `T9_KAPPA`, `T9_KAPPA_TEMP` (used only for the t2, t3 and projection scripts that read these from `cm_params()` defaults). Thin wrappers `t9_fit_joint.R`, `t9_fit_offers.R`, `t9_validate.R`, `t9_t2_cost_match.R`, `t9_t3_family_glitch.R`, `t9_t3_premium_index.R`, `t9_run_projection.R` each source the prelude then run the original script unchanged. `t9_cfgA.sh S` exports the config A environment. With scale 1 and no overrides every wrapper is a no-op (regression check below).
- **Fit procedure.** Theta from R0 (household loop `fit_joint.R pairs`); then, at each beta, permanent kappa from employer -3.5M (`fit_offers.R fit`), reading insured; beta interpolated to insured +3.4M; temporary kappa from employer -2.1M. Three workers at a time, background, progress files.

## 2. Regression check (scale 1, defaults, wrappers)
| Quantity | Target (session 14) | Wrapper at scale 1 |
|---|---|---|
| R0 | 1.035 | 1.0347 (`fit_joint.R point 1.05e-3 0.030`) |
| Permanent kappa 2.45e-4, employer | -3.50M | -3.50M (insured +3.41, marketplace +6.60, benchmark -4.87%) |
| Temporary kappa 9.75e-5, employer | -2.10M | -2.10M (insured +4.04, marketplace +5.96, benchmark -5.57%) |
Reproduced exactly; the wrappers change nothing at scale 1.

## 3. Config A profile and fit
Profile at the current parameters (scale 0.89, spend 0.7909, segment ON, beta 1.05e-3, theta 0.030, kappa 2.45e-4 / 9.75e-5): R0 **1.0017** (not 1.035), employer -3.43M, insured +3.26M, benchmark -5.69%; temporary employer -2.30M, insured +3.76M. Family calibration with the segment: 559 iterations, setup 104 s (3 processes running). The household-loop took 4 iterations.

R0 versus theta (beta 1.05e-3): 0.030 1.0017; 0.040 1.017; 0.045 1.024; 0.050 1.031 (roughly 1.45 per unit theta). Beta grid at theta 0.0535, kappa fitted to employer -3.5M: beta 0.95e-3 insured +3.15M (kappa 2.40e-4); 1.05e-3 +3.34M (2.33e-4); 1.15e-3 +3.51M (2.27e-4). Interpolated to +3.4M: beta 1.085e-3; theta lowered to 0.0528 to hit R0 1.035.

**Fitted config A:**
| Parameter / target | Fitted | Target | Hit |
|---|---|---|---|
| theta (R0) | 0.0528 | R0 1.035 | R0 1.0352 yes |
| beta, with permanent kappa (insured) | 1.085e-3 | +3.4M (60437) | +3.40M yes |
| permanent kappa (employer) | 2.304e-4 | -3.5M | -3.50M yes |
| temporary kappa (employer) | 5.173e-5 | -2.1M (S.3385) | -2.10M yes |
Household-only loop at the fit: benchmark -8.07% (CBO steady state about -8.2%), uninsured -4.22M, marketplace +5.54M.

## 4. Held-out scores, side by side
"Defaults" = session 14 parameters, no segment (t8c OFF rows, same code); "t8c ON" is the segment alone at the old parameters (shown for glitch only). Millions of persons unless stated.

**4a. S.3385 composition (validate.R, 2028), temporary kappa; and 60437 permanent offers**
| Measure | CBO | Defaults, temp | Config A, temp | Defaults, perm | Config A, perm |
|---|---|---|---|---|---|
| Insured (fit in perm: 3.4; temp CBO 4.0) | 3.4 / 4.0 | 4.04 | 4.04 | 3.41 | 3.40 |
| Marketplace (CBO 6.2 S.3385; 6.9 for 60437) | 6.2 / 6.9 | 5.96 | **5.72** | 6.60 | **6.34** |
| Medicaid/CHIP | 0.4 / 0.5 | 0.41 | 0.39 | 0.50 | 0.49 |
| Outside marketplace | -0.5 / -0.5 | -0.23 | **+0.02** | -0.19 | **+0.07** |
| Employer (fit) | -2.1 / -3.5 | -2.10 | -2.10 | -3.50 | -3.50 |
| Benchmark premium % | -9.0 / -7.6 avg | -5.57 | **-7.84** | -4.87 | **-7.05** |
| Offers lost (M) | | 1.07 | 0.48 | 2.70 | 2.16 |
| OEP pattern correlation | | 0.41 | **0.51** | 0.35 | **0.41** |
Base R0 1.035 in both (fitted). Logs `s15d_t9_validate_{perm,temp}.log`; CSVs `validation_cbo2028_20261127_085442_*` (perm) and the matching temp stamp.

**4b. Cost (t2 base, permanent offers, 2026 dollars, annual).** CBO 60437 comparator 38.0 total / 33.8 new-enrollee ($B, /9), 34.2 / 30.4 (/10), average new credit $5,370 nominal ($4,429 in 2026 dollars, deflator 1.2125).
| | Defaults (t2/t8a) | Config A (0.89) | CBO | A / CBO at /9 | A / CBO at /10 |
|---|---|---|---|---|---|
| Total increase ($B) | 49.8 | **39.2** | 38.0 / 34.2 | **1.03** | **1.15** |
| New-enrollee cost ($B) | 43.3 | 35.1 | 33.8 / 30.4 | 1.04 | 1.15 |
| New enrollees (M) | 6.61 | 6.35 | 6.9 | | |
| Avg credit per new enrollee | $6,549 | $5,521 ($6,695 in CBO-year dollars) | $5,370 | **1.25** (was 1.48) | 1.25 |
| Share of increase to new enrollees | 87% | 89% | 89% | | |
| Share of increase under 400% FPL | 72-75% | 79% | 69% | | |
| Fully subsidized, enrollees (new enrollees) | 46% (n/a) | 45% (24%) | "about 30%" | | |
| Baseline outlay ($B) | 100.4 | 87.9 | | | |
By band (new entrants, M; average credit in CBO-year dollars as ratio to CBO): under 400%: 4.63M (CBO 3.4M), ratio 0.95; 400-499 0.82M (1.4M) ratio 1.59; 500-599 0.32M (1.0M) 1.79; 600-749 0.27M (0.7M) 1.68; 750+ 0.31M (0.4M) 1.89. Entrants above 400%: 1.72M vs 3.5M, average ratio 1.69. So the vintage correction brings the under-400 per-person credit to CBO's but not above-400; and the entrant mix miss (too many under 400, too few above) is unchanged. File `s15_t2_base_year_{summary,bands}_20261127_085442.csv`.

**4c. Family glitch fix (58313 mirror; t3, mode 1, permanent offers, segment ON in both baseline and fix)**
| | CBO | Defaults (t3, seg OFF) | t8c, seg ON only | Config A |
|---|---|---|---|---|
| Uninsured | -0.4 | -0.84 | -0.30 | **-0.29** |
| Nongroup | +0.9 | +1.12 | +1.01 | **+0.93** |
| Employer | -0.6 | -0.77 | -1.10 | -1.00 |
| Medicaid/CHIP | +0.1 | +0.48 | +0.39 | +0.35 |
| Cost ($B per year) | 5.08 (FY26-32 avg) | 10.3 | 6.47 | **5.12** |
Static / household-only rows and mode 2 (firewall binds reporters; uninsured -1.4, nongroup +3.2, cost $19.8B, not the CBO comparator) are in `s15_t3_family_glitch_20261127_085909.csv`. Cost per net new nongroup enrollee about $5.5k vs CBO's $5.1-5.6k. Caveat unchanged: segment calibration was designed after seeing the glitch miss, so this is a soft test; and the employer overshoot (-1.0 vs -0.6) and Medicaid (3.5x) persist.

**4d. Premium-index rule (61734 nullification; t3)**: variant A with permanent offers: insured +0.29M (CBO +0.2, within rounding), outlay +$2.19B per year (defaults $2.5B), ten-year $27B (H-scaled) vs CBO $14.4B (crude scaling, as before). Variant B (also scales MOOP, upper bound): +0.71M, $7.5B per year. File `s15_t3_premium_index_20261127_085909.csv`. Weak evidence, as the protocol says.

**4e. Yearly paths and projection years (aligned, offers, transition layer; run_projection 2026-2035 plus `t4_transition.R`)**
- S.3385 insured, layer vs CBO (2026-2029): 0.40 / 3.04 / 3.81 / 1.07 vs 0.4 / 3.0 / 4.0 / 1.1; mean absolute error 0.07M (static 1.49M). Same as the defaults' 0.07 (the layer was fitted on S.3385, lambda_c 0.72, lambda_p 0.61, identical).
- 61734 held out (2026-2035 insured): layer 0.17M vs static 0.23M (defaults 0.16 / 0.22).
- Static 61734 insured 2027-2035: 3.41 to 3.84 vs CBO 3.5-3.8. **Benchmark premium response in projection years overshoots**: static -10.1% (2027) to -10.7% (2028) to about -9.4% (2035) vs CBO -7.6% flat; with the layer -7.0 (2027), -9.2 (2028), -10.1 (2029), -9.4 (2035). S.3385 benchmark with layer -6.65 / -9.62 / -3.75 vs CBO -5.7 / -9.0 / -3.3. The sicker aligned baseline pool deepens selection after 2026, as session 12 found; with theta now larger, it overshoots instead of undershooting.
- Decade FY cost, static, permanent: **$458.5B** (defaults $579B) vs CBO deficit effect $349.8B (ratio **1.31**, defaults 1.66) and the lead's gross-credit proxy about $434B (ratio about 1.06, an approximation); with layer $442.8B. S.3385 decade: static 100.8, layer 64.5 vs CBO deficit 82.9 / outlays 64.8.
- 2026 projection-base baseline R0 1.0352.

## 5. Sensitivity to the vintage scale (no refit; beta 1.085e-3, theta 0.0528, kappa 2.304e-4 / 5.173e-5, spend = S/1.1253)
| S | R0 | Employer perm (target -3.5) | Insured perm (3.4) | Marketplace perm | Outside perm | Benchmark perm | Insured temp / employer temp | Total cost $B (/9; /10 ratio) | New enrollees M | Avg credit |
|---|---|---|---|---|---|---|---|---|---|---|
| 0.85 | 1.0249 | -3.33 | +3.39 | +6.18 | +0.04 | -7.06% | 3.98 / -2.05 | 36.9 (0.97; 1.08) | 6.20 | $5,257 |
| **0.89** | **1.0352** | **-3.50** | **+3.40** | +6.34 | +0.07 | -7.05% | 4.04 / -2.10 | **39.2 (1.03; 1.15)** | 6.35 | $5,521 |
| 0.92 | 1.0423 | -3.61 | +3.33 | +6.41 | +0.04 | -6.85% | 4.02 / -2.13 | 41.1 (1.08; 1.20) | 6.42 | $5,752 |
What moves: R0 is not invariant to the scale even with claims scaled proportionally (1.025 to 1.042 over 0.85-0.92): contributions, the CSR load and the segment shifters are not scaled. Coverage fit targets are robust (insured within 0.07M, employer within 0.17M), the premium response moves by 0.2 points, and cost moves about $2.1B per 0.03 of scale (about 5%). So the vintage choice matters for cost and hardly at all for coverage. At 0.85 the average credit ratio is 1.19, at 0.92 1.30.

## 6. Success criteria in the protocol
1. Insured, employer, marketplace, Medicaid within about 0.3M on both scores: **insured, employer, Medicaid: met. Marketplace: not met** (S.3385 -0.48M; 60437 permanent -0.56M vs 6.9; was -0.24 / -0.30). **Outside marketplace (a score in the held-out list): not met** (+0.52 / +0.57M off, was 0.27 / 0.31).
2. Cost per head and total fall materially, total within 1.15 at /9: **met** (total 1.03 at /9, 1.15 at /10; per-head 1.25 from 1.48; but the entrant mix is unchanged).
3. Glitch moves toward CBO without worsening S.3385 or 61734 coverage scores by more than 0.3M: **met on the coverage totals** (insured unchanged; marketplace and outside each move away from CBO by 0.24-0.29M, just under 0.3; 61734 insured error 0.17 vs 0.16). Glitch moved toward CBO in uninsured, nongroup and cost; employer and Medicaid still miss.
4. "If the four fit targets cannot be hit together, that is a result": they can be hit together; no extra parameter was needed.

## 7. Runs (2026-11-27; times from progress and time files; "avoidable" = I could have saved it)
| Run | Command (all from project root; env `. choice_model/analysis/t9_cfgA.sh S` plus `HISIM_PROGRESS_TAG`) | Time | Wall | Avoidable |
|---|---|---|---|---|
| Regression x3 (parallel) | `t9_fit_joint.R point 1.05e-3 0.030`; `t9_fit_offers.R points 2.45e-4`; `... 9.75e-5` (scale 1, no env) | 08:19-08:22 | 3.2 min | no |
| Config A profile x3 | same, config A | 08:22-08:25 | 2.8 min | no |
| Theta grid | `t9_fit_joint.R pairs 1.05e-3,1.05e-3,1.05e-3 0.040,0.045,0.050` | 08:25-08:27 | 1.9 min | no |
| Beta grid at theta 0.0535 x3 | `t9_fit_offers.R fit -3.5 1e-4 6e-4` with `HISIM_FIT_BETA` 0.95/1.05/1.15e-3 | 08:27-08:42 | 14.5 min (about 6 evaluations each at about 100 s under load) | partly: the bracket 1e-4..6e-4 was wide (6e-4 never useful) |
| Final fit x3 | perm fit, temp fit, `t9_fit_joint.R point 1.085e-3 0.0528` | 08:42-08:55 | 13 min (temp fit 9 evaluations) | partly: temp bracket was wide |
| validate perm, validate temp, t2 base | `t9_validate.R 1.085e-3 0.0528 0.7909` (HISIM_OFFERS=1 and temp with kappas), `t9_t2_cost_match.R base` | 08:54-09:03 | 4.3 min / about 5 min / 4.3 min | no |
| t3 glitch, t3 index | `t9_t3_family_glitch.R`, `t9_t3_premium_index.R` | 08:59-09:15 | 15 min glitch (modes 1 and 2, both baselines), 11 min index | glitch mode 2 and reverse rows not needed for the comparison (about 5 min) |
| Sensitivity 0.85, 0.92 (points then t2) | `s15d_t9_sens.sh S` | 09:04-09:16, 09:14-09:28 | 11 / 13 min | no |
| Projection 2026:2028, 2029:2035 (killed after 2032), 2033:2035 | `s15d_t9_proj.sh YEARS TAG` (`run_projection.R aligned`, `HISIM_OFFERS=1 HISIM_PROJ_PTC_FULL=1 HISIM_PROJ_FIXPREM=1`) | 09:11-09:30; 09:19-09:33; 09:28-09:39 | 19 / 14 / 11 min | yes about 4 min (chunk b started 2033, duplicated by chunk c) |
| `t4_transition.R` | `Rscript choice_model/analysis/t4_transition.R projection_aligned_s15d_t9{a,b,c}.csv` | 09:39 | seconds | no |
Total about 1 h 25 min including waits. At most 3 R processes at once; no run exceeded 20 minutes; no run failed. Wasted: two foreground `until` loops mis-sized the wait (no compute); the second `s15d_t9_sens.sh 0.92` launch was a normal run.

## 8. Decisions and empirical-meaning flags
Decisions (DECIDED, AI, delegated, for the lead to record):
- T9-1: implement scaling by masking `readRDS`/`source` in an analysis prelude rather than copying the shared scripts; every held-out analysis then runs the unchanged original script. Reason: no edits to files other agents or the lead may rely on, and the scale-1 regression proves equivalence.
- T9-2: fit order theta (R0) then (beta, permanent kappa) then temporary kappa, with beta set by linear interpolation of insured (+3.4M) over three betas (one extra interpolation, fit tolerance: insured +3.40 vs 3.4, R0 1.0352 vs 1.035). Not exact to many digits; within the rounding CBO reports.
- T9-3: scale 0.89 kept as central; 0.85 and 0.92 only as sensitivity (no refit), per the brief.
- T9-4: projection chunk b (2029:2035) was killed after it finished 2032 (it had begun 2033, which chunk c was computing); chunk b's CSV holds 2029-2032 only, chunk c 2033-2035, so the three files cover 2026-2035 with no duplicates.
Changes empirical meaning (flagged):
1. **HISIM_SPEND_SCALE = S/1.1253 and premium scale 0.89 are an analysis configuration**, not defaults. The scale is a judgment from the t8b vintage arithmetic (0.85-0.92), not fitted.
2. **theta 0.030 to 0.0528** (the uninsured medical-debt cost rises 76%) and **temporary kappa 9.75e-5 to 5.17e-5**: fitted values under config A; they change coverage, premium response and the S.3385 offers mechanism. The temporary offers lost fall from 1.07M to 0.48M of holders; the permanent/temporary kappa ratio (0.22) is a statement about how the replica's offer-drop logit responds that CBO does not give.
3. Premium scaling leaves contributions (applicable percentage x income) unscaled, so credits fall more than benchmarks, and the effect of the scale on cost is partly the contribution/benchmark ratio, not only "price level".
4. R0 is not invariant to the consistent spend scaling (1.0017 at theta 0.030 versus 1.0352 at 1.0), because the claims scaling does not scale fixed dollar items. I fitted theta to R0 1.035 anyway, as the protocol says.
5. Segment calibration ON also changes the base for every scenario, not only glitch scoring (shifters, R0).

## 9. Files
Created (all new; nothing existing edited): `choice_model/analysis/t9_prelude.R`, `t9_cfgA.sh`, `t9_fit_joint.R`, `t9_fit_offers.R`, `t9_validate.R`, `t9_t2_cost_match.R`, `t9_t3_family_glitch.R`, `t9_t3_premium_index.R`, `t9_run_projection.R`. Drivers and logs in `choice_model/output/` with tag `s15d_t9` (`s15d_t9_prof.sh`, `_g1/_g2/_g3.sh`, `_h1/_h2/_h3.sh`, `_sens.sh`, `_proj.sh`, matching `.log`, `.time`, `_progress` files). CSVs: `fit_joint_point_20261127_084221.csv` (final theta point), `fit_offers_fit_20261127_084221_s15d_t9_g3_{perm,temp}.csv` (final kappa fits), `fit_offers_fit_20261127_082741_s15d_t9_g2_b*.csv` (beta grid), `fit_offers_points_*_s15d_t9_sens{0.85,0.92}_p.csv`, `s15_t2_base_year_{summary,bands}_20261127_085442.csv` (0.89), `..._091120.csv` (0.85), `..._092213.csv` (0.92), `s15_t3_family_glitch_20261127_085909.csv`, `s15_t3_premium_index_20261127_085909.csv`, `validation_cbo2028_20261127_085442_*`, `validation_oep_20261127_085442_*` (perm) and the temp pair, `projection_aligned_s15d_t9{a,b,c}.csv`, `s15_t4_*20261127_093930*` and `s15d_t9_t4_new.log`.
**Side effect to flag:** the t3 scripts write fixed-name progress files (`s15_t3_glitch_progress.txt`, `s15_t3_index_progress.txt`); my runs overwrote the committed copies (git shows them modified). They are logs only; `git checkout` them if you want the old text.
Reproduce: `. choice_model/analysis/t9_cfgA.sh 0.89`, then `HISIM_FIT_BETA=1.085e-3 HISIM_FIT_THETA=0.0528 Rscript choice_model/analysis/t9_fit_offers.R fit -3.5 1.8e-4 2.8e-4` (and `fit -2.1 4e-5 1.6e-4`); `Rscript choice_model/analysis/t9_fit_joint.R point 1.085e-3 0.0528`; `HISIM_OFFERS=1 HISIM_OFFER_KAPPA=2.304e-4 Rscript choice_model/analysis/t9_validate.R 1.085e-3 0.0528 0.7909` (`HISIM_OFFERS=temp`, kappa 5.173e-5 for S.3385); with `T9_BETA=1.085e-3 T9_THETA=0.0528 T9_KAPPA=2.304e-4 T9_KAPPA_TEMP=5.173e-5`: `t9_t2_cost_match.R base` (needs `HISIM_OFFERS=1`), `t9_t3_family_glitch.R`, `t9_t3_premium_index.R`, and `choice_model/output/s15d_t9_proj.sh YEARS TAG` for projections.

## 10. Still open
- The outside-marketplace sign is now wrong in both S.3385 and 60437 scores (+0.0 to +0.07 vs -0.5); it moved the wrong way with the larger theta and lower offers lost. The channel the replica lacks is unchanged (t7d).
- Marketplace shortfall about 0.5M (both scores), a new miss; likely linked to theta (higher uninsured cost pulls people into any insured type but fewer into the marketplace) and the lower offers lost.
- Entrant mix by income: 4.6M under 400% vs 3.4M, 1.7M vs 3.5M above, average credit above 400% 1.7x CBO's. The cost match at /9 is partly offsetting errors (too many cheap-ish entrants under 400%, too few expensive ones above).
- Glitch employer overshoot (-1.0 vs -0.6) and Medicaid (+0.35 vs +0.1; pub-child channel, needs a different calibrator).
- Projection-year benchmark response now overshoots CBO (-9 to -11 vs -7.6) because the aligned baseline pool is sicker than 2026; the transition layer fitted before the refit was not refit (same lambdas).
- The scale S = 0.89 is a judgment; a June 2024 baseline benchmark path (publication 60039) is not in the repo.
- Not done: refit with the consistent CSR rule on top of config A (the protocol's generosity OFF), and the owner's decision whether config A (spend scaled with premiums) can become a default; I did not change any default.
