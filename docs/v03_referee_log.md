# PROMPT Core v0.3 Independent Referee Log (`docs/v03_referee_log.md`)

Tracks all review rounds, accepted amendments, and any disagreements with independent referees:
- **Referee 1 (Claude Opus 5.5, Herdr tab `t5w`)**
- **Referee 2 (Codex Astra GPT-6.3, Herdr tab `t5y`)**

---

## Round 0 & Round 1: Phase 0 Sources & Phase 1 Preregistration (`docs/prereg_v03.md`)

### Early Red Flags from Claude Opus 5.5 (`t5w`, pre-Phase 1)
1. **Lock offer bug-vs-tension rule BEFORE running `offers = "none"` diagnostics; strike "moves toward CBO" as a bug criterion.** -> **ACCEPTED.** Locked rule in `prereg_v03.md` Section 2 before running any `offers = "none"` policy run.
2. **Tebaldi linear-in-premium $\alpha$ vs. PROMPT $\beta/c$.** -> **ACCEPTED.** Matched $\alpha(\text{fpl})$ slope directly instead of mapping small $\alpha^1$ to $\eta \approx 0$.
3. **Extrapolation cap above 400% FPL.** -> **ACCEPTED.** Set `beta_fpl_hi = 400` Primary, `600` sensitivity.
4. **Saltzman (2019) held-out conflict & single primary $\mu$ source.** -> **ACCEPTED.** Named Saltzman (2019) as single primary $\mu = 0.35$ source and retired Saltzman from held-out checks.
5. **PO solver inertness.** -> **ACCEPTED.** Gated `po_solver = "anderson"` behind explicit switch (`"damped"` default).
6. **Step-by-step attribution ladder.** -> **ACCEPTED.** Built 6-rung ladder (Rungs 0, 1, 2, 3a, 3b, 3c).
7. **Exact KFF/MEPS definitions.** -> **ACCEPTED.** Specified exact samples, years, and variables.
8. **$\eta$-knot correlation diagnostic.** -> **ACCEPTED.** Reported full 8x8 correlation matrix from $(J^T J)^{-1}$.

### Phase 1 Verdicts & Amendments
- **Claude Opus 5.5 (`t5w`):** `APPROVE WITH CHANGES` (3 blocking items + 7 required amendments).
- **Codex Astra (`t5y`):** `APPROVE WITH CHANGES` (5 structured items + visual KFF Figure 7.41 check).

| # | Source | Item | Disposition | Details |
|---|---|---|---|---|
| R1.1 | Claude (Blocking #1) | Public-sector employers (`private == FALSE`, 18.4M offer holders) drop ESI using private-sector AFG elasticities and CPS `P0 = 0.847` (`1 - P0` 4.3x larger than private `1000+`). | **ACCEPTED (pending owner confirmation)** | Added inert-by-default `offer_public_freeze = TRUE` on its own attribution rung (**Rung 3c**); `FALSE` kept as Rung 3b & sensitivity for morning owner review. |
| R1.2 | Claude (Blocking #2) + Codex | `beta_fpl_hi = 400` Primary (600 sensitivity) AND `beta_fpl_lo = 138`; clamping annual `fpl` at 400 clips 18% of Tebaldi's `fpl_proj` top bin. | **ACCEPTED** | Switched income argument to fixed baseline `fpl_proj_base` (0% clamped in Tebaldi universe, invariant across offer states) with `[138, 400]` Primary and `600` sensitivity. |
| R1.3 | Claude (Blocking #3, F(1)) + Codex | KFF EHBS 2026 Figure 7.9 `$1,733` all-worker deductible; Figure 7.41 visually verified `$4,573` MOOP; single `1.05` growth understates 2026 worker contributions (`+16.1%` single `$1,672`, `+9.1%` family `$7,471`); `test_ledger.R:43` hard-coded `1.06`. | **ACCEPTED (Phase 2 follow-up)** | Updated `esi_plan = (1733, 0.20, 4573)`; added inert-by-default `esi_contrib_growth_2026 = c(single = 1672/1440, family = 7471/6850)` in `00_params.R`, `18_esi_contrib.R`, and `18_ledger.R` (keeping `esi_prem_growth_2026 = 1.050` for totals); updated `test_ledger.R:43` to read `prm$esi_prem_growth_2026`. |
| R1.4 | Claude + Codex | Reword AFG `holders_drop` justification (estimand alignment, not unqualified Bayes identity); report observed vs. expected offers by size bin, 7.7M unmatched holders, symmetry check, and corrected all-worker sensitivity + synthetic unit test. | **ACCEPTED** | Updated `v03_sources.md` Section 2 and `prereg_v03.md` Section 2.2. |
| R1.5 | Claude + Codex | Match Tebaldi income-slope target estimand identically (age-FE WLS log-log projection of published $\alpha_t(a, f)$ on PROMPT's fixed baseline Tebaldi universe across 2014-2017); divide family HIU shock by `0.120 * n_mkt`. | **ACCEPTED** | Computed exact matched target `-0.05803` (SE `0.05834`) on PROMPT's frozen baseline Tebaldi universe; recorded equal-year local elasticity `-0.02873` (`SE 0.0494`) as descriptive cross-check. |
| R1.6 | Claude + Codex | Exact Wharton WP (June 2018) Table 12 Saltzman $\lambda$ values (`CA: 0.308/0.363/0.328`, `WA: 0.356/0.564/0.405`, 4 non-inertia mean `0.34925 -> 0.35`); disclose structural transfer; use sensitivity bracket `{0.31, 0.35, 0.405, 0.50}`. | **ACCEPTED** | Updated `v03_sources.md` Section 3.1 and `prereg_v03.md` Sections 4 & 6.3. |
| R1.7 | Codex + Claude | Provide reproducible MEPS script (`meps_medicaid_oop_share.R`) specifying `MCD..X` edited indicators and `PERWT > 0`; reconcile family 3-band thin cells (`hu$head_age`). | **ACCEPTED** | Added `choice_model/data_build/meps_medicaid_oop_share.R` and reconciled family 3-band counts (`OFF 26/40 -> 6/15`, `MCD_elig 9/40 -> 3/15`, `MCD_rep 9/40 -> 0/15`). |
| R1.8 | Claude + Codex | Add Rung 0b (v0.2.5 + AFG `holders_drop` only); separate Rung 3 into `3a` (+ $\eta$), `3b` (+ AFG `holders_drop`), `3c` (+ `offer_public_freeze`); disclose `fpl_proj_base` vs. annual `fpl` log-beta difference; treat correlations as diagnostic only; test PO Anderson solver against `inner_maxit = 500`; update low-income expected directions (`<=138% FPL` $\beta$ down ~28%). | **ACCEPTED** | Updated `prereg_v03.md` Sections 5, 6, 7 and `20_v03_fit.R` (`R0b_v025_holders_drop`, `fpl_proj_vs_annual_beta_diag.csv`, `afg_kappa_modes.csv`). |

### Unresolved Disagreements & Pending Owner Confirmations (Phase 1 / Phase 2)
- **Unresolved referee disagreements:** None. All blocking items (including Claude F(1) `esi_contrib_growth_2026`) were implemented before running Phase 3 fits.
- **Pending owner confirmation (morning review):**
  1. `offer_public_freeze = TRUE` as primary (Rung 3c) vs. `FALSE` (Rung 3b sensitivity): both are reported side-by-side in `ladder.csv` and `sensitivities.csv`.
  2. Local archival PDFs of Saltzman (2019 JHE) and KFF EHBS 2026 (`references/external/`): check whether direct downloads succeed before lock or flag for manual archiving.


---

## Round 2: Phase 2 Plumbing Code Audit (`2143616` -> `d34758c`)

- **Codex Astra (`t5y`):** `REJECT AS COMMITTED` on `2143616` (caught Tebaldi S2/S3 typo in `tier1_v03.R`, missing `obs_dual`, `cm_read_config` schema error, `budget_frac = Inf` NaN guard, `all_workers_fixed` wages/tier, `13_projection.R` `esi_contrib_growth_2026` projection scaling, PO paired verification). Re-audited `d34758c`: cleared for ladder with 2 pre-lock follow-ups (`PEIO1COW` vs. `LJCW` quantification; move candidate export after gate checks).
- **Claude Opus 5.5 (`t5w`):** `APPROVE FOR PHASE 3 LADDER` on `2143616` with 8 code-review items (`13_projection.R` scaling, non-tautological MBI ledger checks, BHP/1332 fixed-offer output change disclosure, public-freeze unmatched fallback, strict `fpl_proj_base` error, covered-AV pin tolerance `6e-4`). Re-audited `d34758c`: confirmed fixes, requested exact `test_mbi_v02` PASS lines.

### Exact `test_mbi_v02.R` Verification Log (Committed Tree; Caught & Fixed `mbi_ledger()` State-FMAP Omission)
Running `t5w`'s cross-implementation check initially caught a real `$9.3M` Medicaid discrepancy at `fac = 1.05`: `mbi_ledger()` (`choice_model/R/26_medicare_buyin.R:1033`) called `ledger_medicaid()` without passing `age_19_25_ratio`, `dual_cost_share`, and `fmap` from `pc`. After fixing that bug and comparing against `ledger_compute(..., ledger_esi_budget_split = TRUE)` on the same OASDI-capped basis, every check passed (`choice_model/output/v03_fit/test_mbi_v02.log`):

```text
PASS: ledger (offers=none): offer_change_gain_B = 0.0e+00 (exact 0)
PASS: cross-impl vs ledger_compute() at active=FALSE, fac=1.05: max |diff| 0.00e+00 (PTC 0.0e+00, MCD 0.0e+00, ESI 0.0e+00, BHP 0.0e+00, Net 0.0e+00)
PASS: ledger (offers=perm): ESI gain +3.94B = vol_er(+0.00) + vol_ee(+0.20) + offers(+3.74); BHP/1332 +0.00B; net +5.46B
PASS: covered AV 55-64 matches v0.2.4 consensus: bare=0.791 (0.791), medigap=0.918 (0.918), ma=0.824 (0.824)
PASS: ledger at fixed offers (dv0): offer_change_gain_B = 0.0e+00 (exact 0)
ALL PASS test_mbi_v02 (213 s)
```

---

## Round 3: Phase 3 Attribution Ladder Audit (`f51b5b0`)

- **Claude Opus 5.5 (`t5w`):** `APPROVE WITH CHANGES` for Phase 4 lock (zero firewall violations, zero refits requested). Independently verified Jacobian cond `3.4785`, eta-knot correlations, coverage conservation across all 7 rungs, and identical loss across R3a/b/c.
- **Codex Astra (`t5y`):** `APPROVE WITH CHANGES` for Phase 4 lock (zero refits requested). Independently reproduced frozen WLS slope `-0.05802509` (SE `0.05834106`), pos-matched `-0.05386640` (`0.05559334`), Jacobian within `4.6e-12`, cond `3.478515`, max eta corr `0.450428`, and all 7 numerical fit checks.

| # | Source | Item | Disposition | Evidence / Output |
|---|---|---|---|---|
| R3.1 | Claude #1 | Prereg Section 7 magnitude note assumed fixed knots; knots rose 26-31%, so realized `<=138%` fell 11-14% (crossover 162%) and `>=400%` rose 118-126%. Add dated addendum BEFORE any held-out or Tier 2 run. | **DONE (before held-out/Tier 2)** | Dated addendum added to `docs/prereg_v03.md` Section 7 in `f51b5b0`. |
| R3.2 | Claude #2 | Parameter SEs from `(J'J)^-1` (`SE(eta) = 0.0585`, 95% CI `[0.762, 0.991]`, log-knot SEs `0.055-0.099`) + `eptc_perm` at `eta +/- 1.96 SE`. | **DONE** | `results/validation_v2/v03_fit/parameter_se.csv`, `eta_ci_sensitivity.csv` (`+3.15M` / `$43.23B` to `+3.10M` / `$43.16B`). |
| R3.3 | Claude #3 | Attribution gaps: (a) R2->R3a by FPL band; (b) 4-way offers_lost split including 5.55M unmatched `PEIO1COW 0/6-8` holders. | **DONE** | `eptc_by_fpl_r2_r3a_r3c.csv`, `offers_lost_4way_split.csv`, `unmatched_other_holders_profile.csv` (22.2% / `0.502M` of lost offers from retired/NILF/self-employed `COW 0/6-8`). |
| R3.4 | Claude #4 + Codex | Post-ladder provenance & committed-tree reproduction diff; solver convergence check before export. | **DONE** | Committed-tree R3c diff vs. `ladder.csv` `<= 6.49e-13`; `20_v03_fit.R` gates check `stop_reason` and `kap3b$convergence == 0` before export. |
| R3.5 | Claude #5-8 + Codex | Disclose zero-alpha by `|ln(fpl_proj/fpl)|` (`52.0%` in exact-match rows; `7.24%` ANY floor hit), `P0` expected 98.15M vs. observed 84.53M vs. matched 77.47M, `all_workers_fixed` `+33%` small-firm sensitivity, `PEIO1COW` vs. `LJCW` `0.037M` deviation, BHP/1332 fixed-offer MBI delta (`+$0.205B` on v0.2.5), search asymmetry, 1-df J-stat non-validation, and R3b beside R3c in Tier 3. | **DONE** | Logged in `docs/v03_decisions.md`, `results/scorecard_v03/RESULTS.md`, `prompt_v03_report.html`, and `healthcare_model_slides.qmd`. |
| R3.6 | Codex + Claude | Paired-point PO Anderson vs. `damped_500` on `offers = "none"` and `"perm"` checking both `(L, L_po)` raw residuals `< 1e-8` and root agreement `< 1e-6`. | **DONE** | `results/validation_v2/v03_fit/heldout/po_anderson_paired_verification.csv`: zero cap hits, `inner_gap <= 1.32e-10`, root diffs `<= 3.32e-9` (15 vs. 97 iters at solved `none` root). |
| R3.7 | Claude F(4) + #7 + Phase 4 | KFF ESI AV & `D = 1955` check, R3b side-by-side Tier 3, and full regression suites (`run_fast_tests.sh` + `run_slow_tests.sh`). | **DONE** | `esi_plan_design_check.csv` (`AV = 0.814` at `D = 1733`; `D = 1955` moves ePTC `+0.001M / +$0.08B`), `policy_scores_r3b_unfrozen.csv` (all 4 offer-responsive policies), **16/16 fast PASS**, **11/11 slow PASS** (`check_v02_fixture` `MATCH` on all 6 sections). |

---

## Owner Action Items (Morning Review)

1. **Structural ruling on `offer_public_freeze = TRUE` (Rung 3c) vs. `FALSE` (Rung 3b):** **RESOLVED (2026-12-19).** Owner Mike Konczal ruled to keep `offer_public_freeze = TRUE` on structural grounds (government employers do not cancel health benefits under private-firm AFG slopes). Rung 3b stays reported alongside Core v0.3 in `results/scorecard_v03/RESULTS.md`, `prompt_v03_report.html`, and `results/scorecard_v03/policy_scores_r3b_unfrozen.csv`.
2. **Optional local PDF archiving (sandbox has no network):** Run these two commands from the repo root if you want local copies archived in `references/external/`:
   ```bash
   mkdir -p references/external/saltzman_2019_jhe references/external/kff_ehbs_2026
   curl -L "https://faculty.wharton.upenn.edu/wp-content/uploads/2017/02/ACA-Demand-Paper.pdf" -o references/external/saltzman_2019_jhe/Saltzman_2018_WP_ACA_Demand.pdf
   curl -L "https://www.kff.org/health-costs/2026-employer-health-benefits-survey/" -o references/external/kff_ehbs_2026/kff_ehbs_2026_landing.html
   ```
   (Confirm Saltzman JHE 2019 published Table 12 against the Wharton WP Table 12 figures verified by Codex Astra.)
3. **Branch merge & release tag:** Branch `v0.3` is kept unmerged, unpushed, and untagged (`v0.3.0`) pending your review.


---

## Round 4: Final Core v0.3 Audit (`13f559c`) & Final Resolutions

- **Claude Opus 5.5 (`t5w`):** **`APPROVE WITH CHANGES`** (zero firewall breaches; verified config SHA, addendum timing/numbers, SEs, 4-way split, MBI FMAP fix, PO paired residuals/diffs, honest Tebaldi row 4 grading, sensitivity ranges). Requested 3 doc/attribution tightenings before merge/tag + 5 owner handoff notes.
- **Codex Astra (`t5y`):** **`APPROVE WITH CHANGES`** (zero firewall breaches, no refits recommended; verified config SHA, MBI log + 5-way `0.00e+00`, ledger CSV max `5.7e-14 B`, AV `0.81367`, `D = 1955`, held-out checks, historical/2027, 44 Tier 2 tags, PO AA/paired checks). Flagged `medicare_buyin_L.rds` conservation `+1.255e-12 M`, `pl119_wr_rd`/`medikids` `offers = "perm"`, row-4 range `-1.46` to `-0.49`, verbatim §7 wording, conditional diagonal-weight SE label, `LJCW` bidirectional raw screen counts, and `SM1S/SM2S` joint-cost detail.

| # | Source | Final-Audit Item | Resolution |
|---|---|---|---|
| R4.1 | Claude #1 + Codex | Quote prereg §7 verbatim (`"Slightly more negative"`, `"Substantially more negative, toward -35% to -55%"`, `"Uncertain / likely still overshoots"`); grade direction and magnitude separately; drop `"every movement matched"`; note silver-loading bronze `-13.12 pp` (`direction_misses`). | **FIXED** across `RESULTS.md`, `v03_decisions.md`, `prompt_v03_report.html`, `healthcare_model_slides.qmd`. |
| R4.2 | Claude #2 | Public option `+1.47M` (R3b `+1.30M`) is **above** Urban/RAND (`+0.16M to +1.2M`); run `v0.2.5 L + po_solver = "anderson"` to attribute solver vs. calibration. | **MEASURED & FIXED (`v03_final_attrib.R` -> `po_solver_vs_cal_attrib.csv`):** `v0.2.5 + Anderson` gives `+0.026101M` (diff `-1.6e-6 M`, cap hits `6 -> 0`), proving 100% of the `+0.03M -> +1.47M` jump is calibration (`+1.27M` to R3b, `+0.17M` freeze). Flagged outside comparator range. |
| R4.3 | Claude #3 + Codex | Decompose Tebaldi row 4 across rungs rather than hypothesizing; fix 7-bin range to `-1.46%` to `-0.49%` vs. `-2.48%` to `-1.49%`; note inherited v0.2.5 `SM1S/SM2S` joint-cost detail (`21_v03_heldout.R:60`). | **MEASURED & FIXED (`tebaldi_row4_decomp_r0_r2_r3.csv`):** `R0 -> R2` (`mu = 0.50 -> 0.35`, `eta = 0`) moved row 4 by `-0.02` to `+0.02 pp` (near zero); `R2 -> v0.3` (`eta = 0.8767`) drove ~88-90% (`+0.09` to `+0.14 pp`). Ranges & disclosure fixed everywhere. |
| R4.4 | Codex #1 | `medicare_buyin_L.rds` conservation `sum(change_total) = +1.255e-12 M` exceeds prereg §6.2 `< 1e-12` (other 5 policies `<= 2.92e-13 M`). | **LOGGED AS EXPLICIT NUMERICAL EXCEPTION** in `v03_decisions.md`, `RESULTS.md`, `prompt_v03_report.html`, and slides (`1.25e-6` persons; ledger residual `0.00`). |
| R4.5 | Codex #3 | `pl119_wr_rd` (`0.006M` lost) and `medikids` (`0.018M` lost) run `offers = "perm"`, not fixed offers. | **CORRECTED** in `RESULTS.md` and `v03_decisions.md` (R3b covers the 4 major offer-responsive policies). |
| R4.6 | Claude + Codex | Precision wordings: conditional diagonal-weight SE label; `11` sensitivity rows = `9` converged + `2` `fixed_hh`; PO paired check scoped to 4 tested points (`0.80` & solved roots vs. `0.60/1.15` defaults); `LJCW` bidirectional raw screen (`13 / 0.038M` vs. `97 / 0.268M`); `budget_frac = Inf` headline prominence; 2.7M retired/NILF (`PEMLR 5/7`) losing `0.21M` offers at `mean d = 0.090` (v0.3.5 fix); CBO `10-yr average annual`; ladder provenance (`d34758c` + non-behavioral post-run guards verified `<= 6.49e-13`). | **FIXED** across all Phase 6 docs, HTML report, and slides. |
