# Session 15b, task t7b: where the generosity configuration's premium response comes from, CMS check of CSR shares, and CSR-consistent variants

Analysis only. No default changed, no shared model code edited, nothing committed. All new code is in new files (section 5). Household-only runs (no employer offers), beta 1.05e-3, singles plus families, enhanced credits vs current law, silver-only CSR loading ON (the session-11 default).

## 0. Bottom line

1. **The index-rate term barely moves; the benchmark gap is almost entirely the silver CSR-load channel.** The standard-claims index rate falls 4.2% to 4.8% in every configuration, generosity or not. The benchmark response ranges from -5.7% to -9.9% only because the silver CSR load (CSR cost per silver premium dollar) is diluted by enrollees without CSR, and that load is 0.33 without generosity, 0.88 at V2.
2. **The V2 load is an artifact of treating silver tiers inconsistently, not a literature-based effect.** In V2 (eps 0.3, AV_ref 0.90) standard silver gets m = 0.71 but the 94% CSR plan gets m = 1.11 (1.56 times standard silver's spending), so the CSR cost per silver premium dollar rises from 0.33 to 0.88. Holding m at 1 for the CSR variants only (csr1) does not fix it: S94 then spends 1.41 times standard silver, load 0.78, benchmark -8.1%. The generosity multiplier on standard silver (m < 1) drives -2.7 points of the -4.3 point gap between no-generosity (-5.7%) and V2 (-9.9%) on its own; the CSR m adds the remaining -1.6.
3. **CMS check.** Model's 94% share of on-exchange silver enrollees is 74.7% to 74.9%. CMS 2026 OEP reports 75.0% in the 30 HealthCare.gov states (the only ones reporting CSR level), so it matches those. But those are the low-income, non-expansion-heavy states. By FPL, nationwide silver is about 65% under 150% FPL (HC.gov 79%, SBE states 42%). Model: 75% under 150% FPL, 87% share 24% (CMS HC.gov 14%, national FPL-implied about 20%), 73% share 0.2% (CMS 2.9% HC.gov), silver without CSR 0.8% (CMS 7.6% HC.gov, about 10% national by FPL). The model's silver pool is too concentrated in CSR, probably by 10 or more points of 94%. Conjecture: it overstates the CSR load; I did not run a reweighted counterfactual.
4. **A physically consistent variant exists at R0 1.037 and spend_scale 1, but needs a tuned AV_ref again.** Variant A (CSR variants = standard-silver m times relative utilization factors 1.03/1.08/1.15, eps 0.2, AV_ref 0.875): R0 1.037, benchmark -6.84%, insured +4.10M. Variant B (CSR variants excluded, m = 1; eps 0.2, AV_ref 0.915): R0 1.035, benchmark -7.64%, insured +3.99M, but internally inconsistent (S94 spends 1.30 times standard silver, load 0.69), so its larger response is the same artifact. Neither AV_ref is a literature value (ESI AV on our population is 0.819).

## 1. What I did and why

Goal: split the benchmark premium response at V2 (HISIM_GENEROSITY=1, eps 0.3, AV_ref 0.90, theta 0.024, spend_scale 1) and at current defaults (spend_scale 1/1.1253, theta 0.030) into (a) index rate (entry/exit plus tier switching) and (b) the silver CSR-load change, under masks on the generosity multiplier m; check the model's CSR shares against CMS; test at most 2 variants that keep R0 near 1.035.

Approach:
- `t7b_decomp.R` is `premium_gap.R` sections 1 and 2e verbatim (identity check passes in every run: stopifnot at 1e-6), with 2a to 2d dropped, plus a silver-by-CSR-tier/FPL table. Masks are applied by wrapping `cm_generosity_m()` after the model files are sourced (shared code untouched). With scope "claims" utility and calibration do not depend on m, so the mask changes only insurer claims. Masks: `all1` (m = 1 on every plan; equals generosity OFF at spend_scale 1), `csr1` (m = 1 on S73/S87/S94 only), `none` (V2 as is), `csrrel` (S73/S87/S94 get m_S times 1.03/1.08/1.15).
- The split of the index rate between entry/exit and tier switching is proportional to the pool-level pp split from premium_gap (exact: both are scaled by R0/Rs0). The CSR-load effect is the residual benchmark minus index rate in percentage points of the benchmark; the benchmark is exactly (1 + index) x (1 + load_enh) / (1 + load_base) - 1 (checked: -6.037 in the default run).
- CMS: state, metal-level, enrollment-status PUF, metal S, status "All", "Total" row excluded, consumer-weighted across state rows. CSR level columns are shares of consumers in the row, reported only for HealthCare.gov states; SBE states show NR. FPL columns are available for all states. CSR tier is tied to FPL (94% to 150, 87% 150-200, 73% 200-250), so FPL shares give an implied national CSR split.

## 2. Runs (EST, 2026-11-27, one R process at a time, threads pinned to 1)

| Run | Command | Start-end | Wall | Avoidable? |
|---|---|---|---|---|
| CMS shares v1 (flawed: included the Total row and SBE NR as NA) | `Rscript choice_model/analysis/t7b_cms_csr_shares.R` | not logged (just before 00:11) | under 10 s | yes (fixed in v2) |
| CMS shares v2 | same | not logged (just before 00:11) | under 10 s | no |
| def (current defaults) | `t7b_decomp.R 1.05e-3 0.030 def` | 00:11:06-00:16:48 | 5.7 min | no |
| v2_none | `HISIM_GENEROSITY=1 HISIM_GEN_EPS=0.3 HISIM_GEN_AVREF=0.90 HISIM_SPEND_SCALE=1 HISIM_T7B_MASK=none t7b_decomp.R 1.05e-3 0.024 v2_none` | 00:16:48-00:20:52 | 4.1 min | no |
| v2_csr1 | same, mask csr1 | 00:20:52-00:23:45 | 2.9 min | no |
| v2_all1 | same, mask all1 | 00:23:45-00:29:20 | 5.6 min | no |
| R0 grid, 3 variants x eps {0.2, 0.3} x AV_ref {0.80 .. 0.92} (30 cells) | `HISIM_SPEND_SCALE=1 Rscript choice_model/analysis/t7b_r0_variants.R` | 00:29:28-00:38:27 | 9.0 min | partly (a coarser grid would do; it located both AV_ref values) |
| Variant A (csrrel, eps 0.2, AV_ref 0.875) | `t7b_run_variants.sh` | 00:38:50-00:42:34 | 3.7 min | no |
| Variant B (csr1, eps 0.2, AV_ref 0.915) | same script | 00:42:34-00:45:53 | 3.3 min | no |

Only one R process of mine ran at any time. The run times differ because other agents' load varied. Total R wall time about 33 min.

## 3. Results

### 3a. Decomposition of the benchmark response (household only, beta 1.05e-3; percentage points of premium)

| Configuration | R0 | m_S / m_S94 | Index rate | of which entry/exit | of which tier switching | CSR load base to enhanced | Silver CSR-load effect | Benchmark change |
|---|---|---|---|---|---|---|---|---|
| Current defaults (scale 0.889, no generosity, theta .030) | 1.035 | 1 / 1 | -4.82 | -2.83 | -1.99 | 0.312 to 0.296 | -1.22 | **-6.04** |
| Scale 1, m = 1 on all plans (all1, theta .024) | 1.181 | 1 / 1 | -4.60 | -2.60 | -2.00 | 0.327 to 0.311 | -1.13 | -5.74 |
| V2, m = 1 on CSR variants only (csr1) | 0.998 | 0.71 / 1 | -4.24 | -2.65 | -1.59 | 0.782 to 0.711 | -3.83 | -8.07 |
| V2 full (none) | 1.036 | 0.71 / 1.11 | -4.47 | -2.68 | -1.79 | 0.881 to 0.773 | -5.45 | **-9.92** |
| Variant A (CSR rel. factors, eps .2, AV_ref .875) | 1.037 | 0.83 / 0.96 | -4.20 | -2.57 | -1.63 | 0.492 to 0.450 | -2.64 | -6.84 |
| Variant B (CSR m = 1, eps .2, AV_ref .915) | 1.035 | 0.77 / 1 | -4.31 | -2.65 | -1.66 | 0.689 to 0.630 | -3.33 | -7.64 |

Notes: (i) the "all1" and "csr1" rows are not at R0 1.035 (1.181 and 0.998), because the claims level moves with m; theta was not re-solved. The decomposition is about the response, which the table shows is insensitive to R0 in its index-rate term. (ii) The pool-level (all tiers at factor 1) change, R1/R0 - 1, is -4.2, -4.0, -2.3, -2.4, -3.4, -2.8 respectively; the CSR-load channel turns it into the benchmark by loading silver only. (iii) CBO: -7.6% (permanent, 61734) and -9.0% (S.3385 2028). CBO's are household plus offers; the model's household-plus-offers response at V2, beta 1.05e-3 is -9.01%, i.e. about 0.9 points smaller in magnitude than household-only -9.92. I did not run offers for the new variants.

What the decomposition shows:
1. Entry/exit and tier switching are stable: index rate -4.2 to -4.8 across all six rows. Generosity does not strengthen adverse selection at the standard-claims level (it weakens it by 0.3 to 0.6 points).
2. The CSR-load effect ranges from -1.1 (no generosity) to -5.5 (V2). Mechanically load falls by 4.8% to 12% in relative terms (default 5.4%, V2 12.0%, A 8.4%, B 8.5%) when non-CSR silver buyers enter, and the level of the load multiplies the dilution. V2's load level is 2.7 times the default's.
3. Ordering of the V2 effect: m on non-CSR plans alone (csr1, CSR m = 1): -3.83 of -5.45; the extra CSR m (S94 at 1.11, S87 0.92, S73 0.73) adds -1.62. So "most of the response comes from induced spending on 87/94 CSR variants" (the t6 statement) is only partly right: more than half of the CSR-load effect appears with CSR m held at 1, because the CSR variants are being compared with a discounted standard silver.
4. Mechanism of the artifact: premiums are anchored to base-year claims (R0), so lowering m on standard silver and bronze and keeping S94 at 1 or above makes CSR cost a much larger share of silver premiums. A plausible real-world silver load is about 0.2 to 0.35 (from memory, not verified here; no CMS PUF field gives it); V2's 0.88 and csr1's 0.78 are far outside it, the default's 0.31 and variant A's 0.49 are not as far.

### 3b. Model vs CMS: silver enrollees by CSR tier and FPL band

CMS 2026 OEP (state, metal, status PUF; silver, all enrollment statuses; consumer-weighted across state rows):

| | HC.gov states (6.15M silver; only these report CSR tier) | SBE states (3.69M silver; CSR tier not reported) | All 54 (9.85M silver, FPL only) | Model, on-exchange silver, singles plus families (base year, 5.0M persons) |
|---|---|---|---|---|
| 94% CSR | 75.0% | NR | about 62% (FPL under 150 share 64.8% x 0.955, the HC.gov ratio of 94% to under-150; estimate) | 74.6% (default), 74.9% (V2) |
| 87% CSR | 14.3% | NR | about 20% (FPL 150-200: 19.7%) | 24.2% / 24.1% |
| 73% CSR | 2.9% | NR | about 6% (FPL 200-250: 5.5%) | 0.2% |
| Silver without CSR | 7.6% (CSR_Cnsmr 92.4%; AIAN-only 0.02%) | NR | about 10% (FPL over 250 plus other) | 0.9% |
| FPL under 100 | 0.9% | 2.7% | 1.6% | 0.1% |
| FPL 100-150 | 77.7% | 39.0% | 63.2% | 74.3% / 74.5% |
| FPL 150-200 | 14.9% | 27.5% | 19.7% | 24.6% / 24.5% |
| FPL 200-250 | 3.0% | 9.7% | 5.5% | 0.2% |
| FPL over 250 (incl. other) | 3.1% | 21.0% | 9.8% | 0.7% |

(FPL bands in CMS: 100-150 and 100-138 overlap; the 100-138 sub-band is not added. Model FPL uses `fpl_proj` as in premium_gap.) Source files: `s15_t7b_cms_silver_csr_shares.csv` (HC.gov only), the decomposition outputs `s15_t7b_decomp_*_silver_csr_shares.csv` and `_silver_fpl_shares.csv`. The all-state numbers were computed in a one-off Python snippet (not saved as a file; the reproduction is the same weighted mean over all 54 rows with Pltfrm SBE and HC.gov).

Reading: the model's 94% share matches the HC.gov states, which are 30 states with a heavy 100-150% FPL skew; it overshoots the national picture implied by FPL (about 62 to 65%). The model's silver has almost no non-CSR enrollees (0.9% vs 7.6% to 10%), and almost no 73% enrollees. Not checked: silver as a share of all marketplace enrollment (CMS 43%, bronze 40%, gold 17%) in the model; the model's pool contains 17.6M persons against CMS's 23.0M plan selections.

### 3c. Candidate physically sensible variants (spend_scale 1, theta 0.024, beta 1.05e-3, household only)

R0 grid (`s15_t7b_r0_variants.csv`) located AV_ref for R0 near 1.035 for each handling of CSR variants: full m (V2 as is): eps 0.3 at 0.90; csr1 eps 0.2 at 0.915; csrrel eps 0.2 at 0.875 (interpolated). Tested exactly two:

| | Current default | V2 full | Variant A: csrrel, eps .2, AV_ref .875 | Variant B: csr1, eps .2, AV_ref .915 |
|---|---|---|---|---|
| R0 | 1.035 | 1.036 | **1.037** | **1.035** |
| Benchmark change | -6.04% | -9.92% | -6.84% | -7.64% |
| Insured change (M) | +4.45 | +3.65 | +4.10 | +3.99 |
| Pool entrants (M) | 5.29 | 4.40 | 4.87 | 4.76 |
| CSR load base | 0.312 | 0.881 | 0.492 | 0.689 |
| CBO | R0 1.03 | | -7.6% (perm) / -9.0% (temp) | insured +3.4 (perm) / +4.0 (temp) (household plus offers) |

(Entrants: pool1 minus pool0 persons in decomposition output; household-only.) Insured in the model rows is household-only and so not directly comparable to CBO's household-plus-offers; use the differences between columns. The V2 row shows insured 0.8M lower than default; A and B recover about half to two thirds of that.

## 4. Decisions made, flags, and what changes empirical meaning

All of these concern analysis variants, none changes a default.

1. Masks wrap `cm_generosity_m` from outside shared code (decision: avoids a shared-code edit and the identity check; valid because scope "claims" keeps utility and calibration independent of m). Not verified by a separate identity run; the `all1` run reproduces the known no-generosity scale-1 R0 (1.181 at theta .024, consistent with t6's 1.195 at theta .030).
2. Household-only runs (no offers), beta 1.05e-3: chosen because decomposition machinery with offers is only approximate (identity within 5%). Offers shave about 0.9 points off V2's response.
3. Variant A uses relative utilization factors 1.03, 1.08, 1.15 for S73/S87/S94 times m of standard silver. **Those factors are from my memory of federal risk-adjustment CSR induced-utilization factors and are UNVERIFIED**, as t6 also flagged; they stand in for "CSR AV effect on spending is small relative to standard silver". CHANGES EMPIRICAL MEANING when on.
4. Both variants use eps 0.2 (RAND) with AV_ref tuned (0.875, 0.915) to R0 1.035. These AV_ref values are above the ESI AV (0.819), so the R0 anchor is again a calibrated stand-in, as t6 said. The R0 values are from the actual decomposition runs (1.037, 1.035), not the interpolation.
5. No variant re-solved theta, beta, or kappa. Neither was run with offers, validate.R, or projection years.
6. Index-rate split into entry versus tier switching is by the pool-level pp shares (see section 1).
7. The "silver load" in this codebase is CSR cost divided by silver gross premiums at factor 1, so values above 0.5 mean CSR cost exceeds half of the silver premium; this is a model quantity, not the market's quoted percent load, although the two are related.

## 5. Files

New (no shared code edited):
- `choice_model/analysis/t7b_decomp.R` (premium_gap sections 1 and 2e plus masks plus silver CSR/FPL shares)
- `choice_model/analysis/t7b_run_decomp.sh`, `choice_model/analysis/t7b_run_variants.sh`
- `choice_model/analysis/t7b_r0_variants.R`, `choice_model/analysis/t7b_cms_csr_shares.R`
- Outputs in `choice_model/output/`: `s15_t7b_decomp_<tag>_<stamp>_{summary,decomp,silver_csr_shares,silver_fpl_shares,silver_load}.csv` for tags def, v2_none, v2_csr1, v2_all1, varA_csrrel_e02_av875, varB_csr1_e02_av915 (the `decomp` and `silver_load` files hold the group and 2e tables); `s15_t7b_r0_variants.csv`; `s15_t7b_cms_silver_csr_shares.csv`; logs `s15_t7b_{def,v2_none,v2_csr1,v2_all1,varA,varB}.log`, `s15_t7b_r0_variants.log`; timing files `s15_t7b_runs_time.txt`, `s15_t7b_r0v_time.txt`, `s15_t7b_var_time.txt`; progress files `s15_t7b_decomp_progress_*.txt`.

Reproduce:
```
export OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
choice_model/analysis/t7b_run_decomp.sh        # def, v2_none, v2_csr1, v2_all1 (about 18 min)
HISIM_SPEND_SCALE=1 Rscript choice_model/analysis/t7b_r0_variants.R    # about 9 min
choice_model/analysis/t7b_run_variants.sh      # variants A and B (about 7 min)
Rscript choice_model/analysis/t7b_cms_csr_shares.R
```

## 6. Established vs conjecture, and what is open

Established (computed here): the index-rate term is -4.2% to -4.8% in every configuration; the V2 benchmark response is driven by the silver CSR-load channel (-5.45 of -9.92 points), with the load at 0.88 against 0.31 by default; holding m at 1 on CSR variants alone does not remove it (-3.83 remains); CMS HC.gov 94% share is 75.0% vs the model's 74.7%; the model has almost no non-CSR or 73% silver compared with CMS; two variants reach R0 1.035 to 1.037 at spend_scale 1 with benchmark responses -6.8% and -7.6%.

Conjecture or not tested: that a plausible real silver load is 0.2 to 0.35 (from memory); that fixing the model's CSR mix (too many 94%, too few 73% and non-CSR) would lower the load and the response (not run); the national 62% 94% share (inferred from FPL, not reported by CMS); the 1.03/1.08/1.15 factors; the household-plus-offers response, insured and outside-marketplace changes at the new variants; whether theta or beta would need re-solving; whether the generosity configuration is worth keeping at all given that the response comes through a silver-tier artifact. Next steps if the lead wants to continue: (a) reweight base-year silver enrollment toward CMS tiers and rerun V2 and A; (b) run variant A with offers and validate.R at beta 1.05e-3 and 2.6e-3; (c) decide whether m should be tied to a single silver m across all four silver variants (relative factors 1, i.e. HISIM_T7B_REL=1,1,1), which I did not test.
