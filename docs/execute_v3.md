# PROMPT v0.3 Execution Plan (`execute_v3.md`)

**Goal:** Resolve the main structural and scorecard misses left in PROMPT v0.2.5 (locked calibration SHA-256 `23ddb0d5...`) while preserving the literature-only calibration firewall.

---

## 1. Scope Ruling: Core v0.3 vs. v0.3.5 Backlog

Ship **Core v0.3** first as a focused steady-state structural release, and hold non-steady-state dynamics, SIPP hours volatility, and secondary module cleanups for **v0.3.5**.

- **Core v0.3 (in scope here):**
  1. Diagnose and address the employer-side ESI over-response (~1.8x CBO on enhanced credits).
  2. Add income heterogeneity to the logit scale $\beta(\text{age}, \text{fpl})$, identified from Tebaldi (2025) online appendix Tables S2/S3.
  3. Replace remaining HISIM2 assumptions and hand-set constants (`mu`, `mcd_oop_share`, ESI plan design and 2026 premium growth, thin-cell OFF age cuts, plus preregistered sensitivities for `budget_frac`, worker WTP weight, and `log_cons_floor`).
  4. Close `mbi_ledger()` with employer offers on, switch `mbi_av()` / `mbi_av_5564()` to covered-benefit Medicare AV, and speed up the Public Option inner CSR solver.
- **v0.3.5 Backlog (deferred out of Core v0.3; listed in Section 7):**
  - Year-one auto-renewal inertia (`choice_model/R/15_transition.R`), SIPP monthly hours volatility for work requirements (`choice_model/R/17_switches.R`), deferred W19 held-out checks (Saltzman by age, CMS OEP 2025-26 by age band, D34 ACS `>400% FPL` age share), MediKids dual-coverage stacking (`choice_model/R/21_kids_family_alt.R`), provenance restorations (`fit_uninsured_wealth.R`, Public Option constants), `mbi_lambda` `{0.1, 0.5}` bracket, and orphan test triage.

**Why split them:** The four Core v0.3 items interact through the same Tier 1 refit ($\beta$, $\eta$, $\mu$, $\kappa_{\text{size}}$) and target the primary misses in `results/scorecard_v025/RESULTS.md`. Adding dynamic inertia or SIPP-based Medicaid rules in the same release doubles the debugging surface and mixes steady-state behavior with transition and administrative dynamics.

---

## 2. Non-Negotiable Rules & Compute Guardrails

### Calibration & Preregistration Firewall
- **Never refit behavioral parameters to held-out targets or outside scores.** CBO, Urban, RAND, Tier 2 real-world backcasts, and held-out literature checks (Tebaldi Table 3 row 4, Cutler ESI take-up, child crowd-out) are evaluation comparators only.
- **Match literature in its own estimand and real 2026 dollars.** Reproduce each study's sample, shock definition, and outcome metric, with dollar shocks CPI-U adjusted to 2026.
- **Preregister before fitting.** Lock target estimands, functional forms, parameter bounds, stop rules, and expected directions in `docs/prereg_v03.md` and get owner sign-off before running any Tier 1 fit.
- **Inert switches by default.** Every new v0.3 parameter or code path must stay off under `cm_params()` defaults and v0.2.5 config settings so v0.2.5 fixtures remain bit-reproducible.
- **Identity regression checks.** Flat-parameter runs (e.g., $\eta = 0$ on top of v0.2.5 knots) must match the v0.2.5 baseline and firm compensating-variation (CV) signals exactly.

### Operational & Code Guardrails (from `AGENTS.md`)
- **Thread pinning & RAM:** Prefix every R invocation with `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1` and call `data.table::setDTthreads(1)` in scripts. On 16 GB RAM, run at most 1-2 R model processes concurrently.
- **Never edit a running R script.**
- **Do not touch `base_file/R/06_taxes_eligibility.R`.** Its MD5 is part of the PolicyEngine cache key; even a comment edit triggers a ~35-minute PolicyEngine rerun.
- **Do not run R inside `references/code_releases/github/`** (PGM's `.Rprofile` bootstraps `renv` into that clone).
- **Known traps:**
  - `data.table::set()` mutates aliased copies in place; use `data.table::copy()`.
  - `score_policy()` mutates `p` in place when `base_cal$p_file` is set; re-read `p` before a second base-state use.
  - Tax-unit join key is composite: always join on `(PH_SEQ, taxunit_ID)`.
  - CPS ASEC weight is `MARSUPWT / 100`; tax-unit `fmwt` is already in millions.
- **File hygiene:** Never commit `.rds`, `.log`, or raw run files in `choice_model/output/` (gitignored). Store tracked tables in `results/` and decision/preregistration records in `docs/`.
- **Style:** Keep prose concise and direct. No em dashes; use they/them for generic people.

---

## 3. Required Pre-Reading

Read these files before editing code or drafting `docs/prereg_v03.md`:
1. `docs/read_me_first.md` (orientation and glossary)
2. `docs/methods.md` (model mechanics, Section 12 firewall, Section 14 limitations)
3. `docs/calibration_and_evidence.md` (Tier 1 inputs, units, held-out checks, disclosures)
4. `AGENTS.md` (working rules, compute limits, known traps)
5. `results/scorecard_v025/RESULTS.md` (v0.2.5 baseline, misses, sensitivities, disclosures)
6. `docs/v025_decisions.md` (W1-W20, especially W5, W12, W14-W20)
7. `docs/v024_consensus.md` (ratified covered-benefit Medicare AV basis and MBI/PO notes)
8. `docs/research/age_beta_consensus/audit_proposed_split.md` (v0.3 deferral scope)
9. Tab 7 of `prompt_v02_report.html` (miss-to-code diagnostic map)

---

## 4. Phase-by-Phase Execution Plan

### Phase 0: Read-Only Diagnostics & Source Extraction (No Behavioral Edits)

1. **Extract Tebaldi (2025) online appendix income slopes:**
   - Pull exact coefficient estimates and standard errors from Tables S2 and S3 ($\alpha = \alpha^0 + \alpha^1 \cdot \text{income}$ by age bin and year) in `references/external/tebaldi_2025_restud/2025_Tebaldi_RESTUD_online_appendix_rdae020.pdf`.
   - Record the income units, deflator year, and sample scope in a small source note (`docs/research/v03_sources.md`) so the Tier 1 income-slope target is exact.

2. **Decompose the employer-side ESI loss:**
   - In v0.2.5, permanent enhanced credits drop ESI by `-6.29M` (`offers_lost_m = 4.31M` vs. CBO `-3.5M`), Public Option drops ESI by `-5.00M` (`offers_lost_m = 2.89M`), and Medicare Buy-In drops ESI by `-1.41M` (`offers_lost_m = 1.08M`).
   - Run `eptc_perm`, `medicare_buyin`, and `public_option` with `offers = list(mode = "none")` against the locked v0.2.5 baseline (`offers = "perm"`) to separate firm offer drops from voluntary worker switching.
   - Audit `choice_model/R/11_employer_offers.R`, `choice_model/data_build/build_synthetic_firms.R`, and `choice_model/R/18_esi_contrib.R` for:
     - how compensating variation ($\Delta \bar{W}$) is aggregated across workers (HISIM2 weight `1/3 + pct/3` vs. equal weight),
     - `offer_mix = "own_cell"` gain-cell behavior under `offer_two_way = TRUE`,
     - firm-size sorting and CV dollar scaling after the v0.2.5 $\beta(\text{age})$ update.

3. **Decompose the `>400% FPL` expiration miss (`-23.9%` vs. `-34.7%`):**
   - Separate behavioral price response from scope differences: off-exchange substitution (`individual_market_gt400 = -19.3%` vs. `marketplace_gt400 = -23.9%` in `results/validation_v2/tier2_real_world_scorecard_v025.csv`) and OEP vs. February effectuation timing.

4. **Gather independent sources for HISIM2 and hand-set replacements:**
   - **Nest parameter $\mu$:** Identify a published, independent Marketplace metal-tier nesting estimate (e.g., verify Saltzman 2019 JHE nesting/price parameters or another cited ACA demand paper). Do **not** fit $\mu$ to Tebaldi Table 3 row 4 or to 2018 silver loading; both are held-out/Tier 2 tests.
   - **Medicaid OOP share (`mcd_oop_share`):** Pull MEPS-HC OOP/total-spending ratio for Medicaid enrollees to replace hand-set `0.02`.
   - **ESI plan design & 2026 growth (`esi_ded`, `esi_coins`, `esi_moop`, `esi_prem_growth_2026`):** Pull KFF EHBS deductible, MOOP, and 2026 premium growth (replacing `1900 / 20% / 5000` and `1.06`).
   - Archive all source citations and download provenance in `references/MANIFEST.md` (and `download_info.txt` where applicable).

---

### Phase 1: Preregistration & Decision Gates (`docs/prereg_v03.md`)

Write `docs/prereg_v03.md` before changing model behavior and obtain owner approval. Specify:
1. **Income-heterogeneity functional form:** Test the candidate spec $\beta(\text{age}, \text{fpl}) = \beta(\text{age}) \cdot (\text{clamp}(\text{fpl}, 100, 600) / 214)^\eta$ (or the linear-in-income / log-FPL form closest to Tables S2/S3), plus how family $\beta$ aggregates across adults (`adult_mean`).
2. **Tier 1 joint fit specification:** Exact moments, weights (SEs), CPI-U deflators to 2026 dollars, and conditional AFG $\kappa_{\text{size}}$ refit.
3. **Sourced constant replacements:** Exact pre-committed values for $\mu$, `mcd_oop_share`, KFF EHBS ESI plan parameters, and MKT/ESI-only Tebaldi age cuts (removing thin cells in OFF, per W12).
4. **Employer-offer decision rule:** Criteria distinguishing a genuine plumbing/aggregation defect (which gets fixed) from an empirical tension between AFG tax-price elasticities and CBO's offer drops (which gets reported, not tuned away).
5. **Stop rules:** Solver convergence, no parameter on a bound, Jacobian condition number `< 1e4`, pooled thin-cell weight `< 10%` in target samples, coverage conservation `< 1e-12`, ledger residual `= 0`.
6. **Expected directions & grading tags:** Pre-commit expected movement on held-out checks (Tebaldi row 4, Cutler take-up, child crowd-out) and Tier 2 backcasts (labeled `post_revision` for previously seen metrics).

---

### Phase 2: Code & Module Implementation (All New Switches Off by Default)

Implement changes behind explicit parameters in `choice_model/R/00_params.R`:

1. **Income-varying logit scale:**
   - Update `cm_beta_single()` and `fm_beta_hiu()` in `choice_model/R/04_utility.R` (and callers in `02_nested_logit.R`, `08_family_utility.R`, `11_employer_offers.R`) to support $\eta$ (`beta_fpl_eta`, `beta_fpl_ref`, `beta_fpl_lo`, `beta_fpl_hi`, defaulting to `eta = 0` / inert).
   - Include the income-heterogeneity parameters in `hiu$beta_sig` so stale `beta_hiu` on an existing `F` object errors immediately (matching the W14 guard pattern).

2. **Employer-offer audit & sensitivity switches:**
   - In `choice_model/R/11_employer_offers.R`, `choice_model/data_build/build_synthetic_firms.R`, and `choice_model/R/18_esi_contrib.R`, add clean switches for any bug fix identified in Phase 0 plus sensitivity arms (equal worker WTP weights vs. `1/3 + pct/3`; `offer_mix` options). Keep `offer_kappa_size` strictly solved from AFG.

3. **HISIM2 assumptions & thin-cell fix:**
   - Parameterize sourced `mu` / `mu_family`, MEPS `mcd_oop_share`, and KFF EHBS ESI plan parameters (`esi_ded`, `esi_coins`, `esi_moop`, `esi_prem_growth_2026`).
   - Update `choice_model/R/05_calibrate.R` and `09_family_calibrate.R` so Tebaldi's 8 age cuts can apply to MKT/ESI cells while keeping coarser age bands on OFF/MCD_elig if preregistered to fix the 39/40 thin single OFF cells flagged in W12.
   - Ensure sensitivity parameters exist for `budget_frac` (e.g., `0.2`, `0.5`, `Inf`) and `log_cons_floor`.

4. **Medicare Buy-In ledger & AV basis (`choice_model/R/26_medicare_buyin.R`, `18_ledger.R`, `scorecard/run_scorecard.R`):**
   - Add an offer-drop vs. voluntary-exit split inside `mbi_ledger()` and wire BHP/1332 hooks so the ESI tax-exclusion offset and `net_fed_1yr_b` compute with zero residual when `offers = "perm"`.
   - Update `mbi_av()` and `mbi_av_5564()` to the standard covered-benefit Medicare AV definition ratified in `docs/v024_consensus.md` ($\text{AV}_{\text{cov}} = 1 - E[\text{oAB} + \text{oD}] / E[A + B + D]$).

5. **Public Option CSR solver acceleration (`choice_model/R/28_public_option.R`):**
   - Diagnose why the inner CSR loop hit its 60-iteration cap 6 times at bracket points in v0.2.5 (`largest gap 6.3e-5`, `4217.7s` runtime) and add damping / Anderson acceleration (or appropriate convergence handling) without changing the fixed-point solution.

6. **Verify backward compatibility & add unit tests:**
   - Confirm bit-identical reproduction of the v0.2.5 fixture with all v0.3 switches off.
   - Add fast/slow tests for: `beta_fpl_eta = 0` identity against v0.2.5, stale `beta_sig` error handling, `mbi_ledger()` zero-residual conservation with `offers = "perm"`, and `mbi_av()` covered-benefit calculation.
   - Run `bash choice_model/ops/run_fast_tests.sh`.

---

### Phase 3: Tier 1 Joint Calibration & Structural Sensitivities

1. **Tier 1 calibration (`choice_model/validation_v2/tier1_v03.R`, `20_v03_fit.R` extending `tier1_v025.R` & `17_v025_fit.R`):**
   - Jointly fit the 7 $\beta(\text{age})$ knots + income-gradient parameter(s) $\eta$ to Tebaldi's 7 age bins, Tebaldi Tables S2/S3 income slopes, and CommCare (in real 2026 CPI-U dollars) under the sourced $\mu$ and data-backed constants.
   - Refit the three AFG offer slopes $\kappa_{\text{size}}$ conditionally.
   - Check all Phase 1 stop rules (convergence, bounds, condition number `< 1e4`, thin-cell share `< 10%`).

2. **Preregistered structural sensitivities (reported, never selected post-hoc):**
   - Vary `budget_frac` (`0.2`, `0.5`, `Inf`), worker WTP weight (`equal` vs. `1/3 + pct/3`), `log_cons_floor`, and alternative $\mu$ values from the sensitivity bracket.

---

### Phase 4: Lock Config, Refresh Fixture & Run Full Verification Suites

1. Save the locked v0.3 configuration (e.g., `choice_model/config/v03_literature.R`, recording its SHA-256 hash).
2. Refresh the v0.3 regression fixture so future edits can test against it.
3. Run both test suites after the final code edit:
   - `bash choice_model/ops/run_fast_tests.sh`
   - `bash choice_model/ops/run_slow_tests.sh`
   - Confirm every test passes cleanly.

---

### Phase 5: Held-Out Checks, Tier 2 Backcasts & Full Scorecard

1. **Held-out literature checks (never fit):**
   - Tebaldi Table 3 row 4 (Silver enrollment own-premium elasticity across all 7 age bins).
   - Worker ESI take-up elasticity (Cutler 2002 band `-0.10` to `-0.03`).
   - Child Medicaid/CHIP crowd-out (Gruber & Simon / Dubay & Kenney band `0.25` to `0.55`).
2. **Tier 2 real-world backcasts (`choice_model/validation_v2/02_backcast_real_world.R`):**
   - 2025-to-2026 ePTC expiration (individual market, Marketplace, `>400% FPL`, off-exchange diagnostic), 2018 silver loading, and Medicaid unwinding destinations. Tag previously seen metrics as `post_revision`.
3. **Full 6-policy scorecard (`choice_model/scorecard/run_scorecard.R` -> `results/scorecard_v03/policy_scores.csv`):**
   - Run `eptc_perm`, `eptc_temp`, `pl119_wr_rd`, `public_option`, `medicare_buyin`, and `medikids`.
   - Verify coverage changes sum to zero within `1e-12` and ledger residuals equal `0` on **all** 6 policies (now including `medicare_buyin`).
4. **Historical tests & ungraded 2027 forecast:**
   - Run `choice_model/scorecard/run_historical_tests.R` (`results/scorecard_v03/historical_tests.csv`) and `choice_model/validation_v2/predict_2027.R` (ungraded).

---

### Phase 6: Review, Docs & Visual Reporting

1. Write `docs/v03_decisions.md` (decision log W-style) and `results/scorecard_v03/RESULTS.md` (headline scorecard, Tier 1 inputs, held-out checks, Tier 2 backcasts, hits, misses, sensitivities, and disclosures).
2. Update `README.md`, `choice_model/scorecard/render_report.R`, and `healthcare_model_slides.qmd`.
3. Regenerate outputs:
   - `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/scorecard/render_report.R`
   - `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 quarto render healthcare_model_slides.qmd && python3 slides_assets/export_pdf.py`
4. Visually inspect the rendered HTML report (`prompt_v02_report.html` or `prompt_v03_report.html`) and slides in the browser.
5. Run an independent referee check on the diff, Tier 1 fit, and scorecard before merging and tagging `v0.3.0`.

---

## 5. Expected Effects, Key Interactions & Watch-Outs

- **Income heterogeneity ($\eta > 0$) vs. employer CV swings:** Flattening the $1/c$ decay from log utility raises price sensitivity above 400% FPL (pulling the `-23.9%` expiration backcast toward the `-35%` to `-55%` band). However, raising $\beta$ at higher incomes also enlarges CV swings for higher-wage workers, which can increase offer drops at higher-wage firms if the employer module is not audited first.
- **Employer offer firewall trap:** If the Phase 0 decomposition (`offers = "none"` vs. `"perm"`) finds a genuine aggregation, sorting, or scaling flaw, fixing it should cut firm offer drops and move `eptc_perm` insured (`+2.07M` -> toward `+3.4M`), `public_option` insured (`+0.03M` -> toward `+0.16M` to `+1.2M`), and `medicare_buyin` draw (away from ESI toward MKT) in the right direction simultaneously. Conversely, if AFG's published elasticities genuinely imply `-5M` to `-6M` ESI drops with no plumbing error, the firewall forbids tuning $\kappa_{\text{size}}$ down to match CBO; document the structural divergence instead.
- **Nest $\mu$ vs. silver loading:** A lower, literature-backed $\mu$ increases within-Marketplace substitution and should close much of the Tebaldi Table 3 row 4 miss (`-0.61%` to `-1.58%` vs. `-1.49%` to `-2.48%`). Note that changing $\mu$ shifts inclusive values and requires refitting $\beta(\text{age}, \text{fpl})$ and $\kappa_{\text{size}}$. On 2018 silver loading, the wrong-sign Bronze share (`-9.3 pp`) also reflects `$0`-premium salience and plan OOP valuation in `choice_model/R/01_plan_design.R`, so $\mu$ alone may not fix silver loading.
- **Closing `mbi_ledger()`:** Adding the offer/voluntary split eliminates `NA` on net federal cost and incorporates the ESI tax-exclusion offset, which reduces net cost below `+$8.61B` gross PTC + `+$0.24B` Medicaid. Even so, net federal cost will stay billions above Urban's `+$95M` unless ESI offer drops shrink substantially.
- **What Core v0.3 will likely not fix on its own:** Base claims-to-premium ratio (`R0 = 1.022` vs. CMS `0.842`), slightly muted benchmark premium feedback (`-3.6%` vs. `-5.7%` to `-9.0%` under $\theta = 0$), and Arkansas work-requirement disenrollment (`76.2%` vs. `~25%`, which waits on SIPP monthly hours volatility in v0.3.5).

---

## 6. Time & Compute Budget

Timings below reflect measured v0.2.5 runs on this 16 GB Mac with thread-pinned R (`OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1`).

### Compute Runtimes

| Step | Measured v0.2.5 | Expected Core v0.3 |
|---|---:|---:|
| Fast unit test suite (`run_fast_tests.sh`) | ~4 sec | ~5 sec |
| Phase 0 ESI fixed-offers diagnostics (`eptc_perm`, `medicare_buyin`, `public_option`) | n/a | ~15-30 min (depends on PO offers=none) |
| Tier 1 joint fit ($\beta(\text{age}, \text{fpl})$ + AFG $\kappa$) | 13.1 min (17 evals) | ~18-25 min per fit |
| Structural sensitivities ($\mu$, `budget_frac`, WTP weight, `log_cons_floor`, constants) | ~25-35 min | ~45-75 min |
| Held-out checks + Tier 2 backcasts + 2027 forecast | ~10-15 min | ~15-20 min |
| Scorecard: `eptc_perm`, `eptc_temp`, `pl119_wr_rd`, `medikids` | 4.1 + 2.4 + 2.6 + 5.3 = 14.4 min | ~15 min combined |
| Scorecard: `medicare_buyin` | 22.5 min | ~22-25 min |
| Scorecard: `public_option` | 70.3 min (60-iter CSR cap hit 6x) | ~20-70 min (faster if CSR loop fixed) |
| Historical tests (`run_historical_tests.R`) | ~5 min | ~5 min |
| Slow test suite (`run_slow_tests.sh`) | 24 min | ~25-30 min |
| HTML report + Quarto slides + PDF export | ~2 min | ~2 min |

- **Total Core v0.3 R compute:** **~4 to 5 hours** end-to-end (including 1-2 diagnostic iterations, final fit, full scorecard, and slow suite; the final lock-and-score pass alone is ~2.5 hours).

### Engineering & Research Effort (Core v0.3)

- **Phase 0 & Phase 1 (source extraction, diagnostics, `docs/prereg_v03.md`):** ~2-3 hours.
- **Phase 2 & Phase 3 (code changes, unit tests, Tier 1 fitter, sensitivities):** ~4-6 hours.
- **Phase 4-6 (scorecard, docs, HTML/slides refresh, referee review):** ~2-3 hours.
- **Total active effort:** **~8-12 hours (1.5 to 2 focused work days)**, overlapping with unattended R compute runs.

---

## 7. Deferred to v0.3.5 Backlog (Out of Scope for Core v0.3)

1. **Year-one auto-renewal inertia (`choice_model/R/15_transition.R`):** Add a sourced switching-cost/inertia module (keeping steady-state $\beta$ for long-run scores) to test the February effectuated Marketplace gap (`-22.2%` vs. `-11.9%`).
2. **SIPP monthly hours volatility (`choice_model/R/17_switches.R`):** Replace CPS annual-work-pattern proxies with SIPP-imputed monthly hours volatility for work-requirement targeting (without modifying `base_file/R/06_taxes_eligibility.R`).
3. **Deferred W19 held-out checks:** Saltzman (2019) by age (verify JHE table and fixed-subsidy design first), CMS OEP 2025-26 enrollment change by age band, and the D34 ACS `>400% FPL` age share.
4. **MediKids dual-coverage stacking (`choice_model/R/20_kids_switch.R`, `21_kids_family_alt.R`):** Revisit family alternative availability so MediKids substitutes for dependent ESI tiers rather than stacking as dual coverage (`+15.77M` dual in v0.2.5).
5. **Provenance & minor cleanups:** Restore `analysis/fit_uninsured_wealth.R` and Public Option constant provenance (or reclassify as assumptions), run the `mbi_lambda` `{0.1, 0.5}` sensitivity bracket, decide `run_projection.R` drift vs. aligned documentation notes, and triage the ~16 orphan tests in `choice_model/tests/`.
