# Feasibility: archived v0.1.10 (archive/v0.1.10-d72, 6aee801) on the 2025 -> 2026 expiration backcast

Read-only scoping report, December 11, 2026. Every claim is labeled READ or INFERRED; nothing was run. The Opus review of the preregistration corrected two points here: Backcast 2 in v0.1.10 defaults to `asec2026_persons_v4.rds`, and the 2025 wealth input is inert under `un_wealth = FALSE`.

Read-only scoping. Nothing was run (no R, no checkout, no repo edits). Labels: READ = seen in code/docs (path or
`T:` = `git show archive/v0.1.10-d72:`); INFERRED = my reasoning, not verified by execution.

## Bottom line
- Primary (2025 base, v0.1.10 d72 on asec2025_persons_v6.rds): FEASIBLE with a driver script and two in-script shims,
  no archive edits. Medium effort, one real unknown (zero-target calibration cells). INFERRED overall; no part was executed.
- Fallback (2026 base, enhanced vs statutory): FEASIBLE as is. v0.1.10 already ran it (D34 expiration contrast), and a
  trace file and result CSVs are on disk. The comparison estimand differs from the backcast (see section 4).
- B2 (250-400% silver loading) in v0.1.10 is natively a 2026-base object, so it needs no 2025 inputs.

## 1. How v0.2 fed the 2025 base (READ: choice_model/validation_v2/02_backcast_real_world.R:24-55, 120-135)
- Person file: data/processed/base_file/asec2025_persons_v6.rds, passed to calibrate_baseline(people, prm, schedules$enhanced).
- Params: cm_params_from_config(v02_literature.R, real_plans=FALSE, wealth_file=wealth_2025.rds, affordability_pct=9.02,
  esi_prem_growth_2026=1, base_align_mkt_u65=NA, pov_guideline_year=2024L). v02_literature.R is preset "d72" plus
  v0.2 overrides (2021 log utility, SCF wealth, size_bins ESI, regularize_shifters, GNL kernel).
- Plan inputs (staged in 61e9391, gitignored, on disk in choice_model/output/phase3-inputs/): exchange_py2025_state_tiers.csv
  (tier_ratio_state B/S=1/G), exchange_py2025_designs.csv (tier_ded, tier_c1, tier_moop), wealth_2025.rds, plus OEP 2025
  metal shares for tier_share_target (data/raw/cms_oep_2025_2026-11-25/...).
- Expiration: solve_premiums(bc$S, bc$F, prm, schedules$current_law_2026, bc$R0, base=bc$base_eval, b0=bc$b0).
- Benchmarks: no ra_* columns in the 2025 file, so the state-median route in person_benchmark() applies (READ 03_singles_data.R).
- Backcast 2 (silver loading) and Backcast 4 use the 2026 file, not the 2025 file (READ script lines 258-262).

## 2. Person-file schema (Q1)
v0.1.10 reads these person columns (READ: T:choice_model/R/03_singles_data.R, 07_family_data.R, 11_employer_offers.R eo_holders):
pid, wgt, GESTFIPS, A_AGE, tax_unit_size, tu_id, hiu_id, hiu_size, hiu_member_type, pe_slcsp_tu, pe_aca_magi_fpl_pct,
pe_aca_magi_2026, pe_disposable_income_hiu, pe_fed_payroll_mtr_wages (NA tolerated via fcoalesce), pe_medicaid_category,
medicaid_chip_elig_hisim, medicaid_chip_elig_rules, lawful_present, cov_{medicare,other,esi,medicaid,marketplace,offmarket}_adj,
cov_esi_out, NOW_OWNGRP, ESICOULD, NOW_MRKS, NOW_PRIV, NOEMP, A_MJIND, WSAL_VAL, fpl_proj_mkt, mkt_sub_adj,
hs_prob_1..16, hs_spend_1..16. Optional: ptc_barred (defaulted FALSE), RatingAreaId/ra_* (v0.1.10 does not read them; the
ra_bench21 lines are v0.2 additions, READ diff 03_singles_data.R).
- All of these are produced by the same base_file/R pipeline that wrote the 2025 file (READ base_file/build_2025_v6.R:1-85;
  names confirmed present in base_file/R/*.R and run_pe.py by grep). The base_file/R diff since the tag is small (03_hiu
  fallback for teen reference persons, 08 model_year arg, 11 year arg, 12 household_file arg); no columns renamed.
- Missing: none found. Renamed: none found. INFERRED: I could not load the rds, so presence of every column in the saved
  file is inferred from the build code and the audit (phase2_structural_verification.md:33 says 142,125 records, 16 health
  states, unique pids, every record has an HIU).
- Semantic changes (READ):
  1. pe_aca_magi_2026 and pe_slcsp_tu are misnamed for 2025: run_pe_2025.py sets TAX_YEAR=2024, COV_YEAR=2025, so they hold
     2024-income MAGI and PE's 2025 SLCSP (run_pe.py:216-241). pe_aca_magi_fpl_pct uses the 2024 HHS guideline.
  2. mkt_sub_adj is not capped at 400% in the 2025 file (11_marketplace_adjust.R diff: max_fpl = Inf for year 2025). v0.1.10
     treats mkt_sub_adj as the reporter flag, so above-400% enrollees keep a credit under the enhanced schedule and lose it
     under current_law_2026 (max_fpl=400). Same as v0.2 behavior (shared code).
  3. Medicaid adjustment is skipped: cov_*_adj equal the raw cov_* (build_2025_v6.R:62-66). v0.1.10 reads cov_*_adj, so it
     simply sees reported coverage.
  4. Health spending is imputed with model_year=2025L (build_2025_v6.R:68) but phase2_structural_verification.md:33 says
     "2026 dollars". Conflict between code and audit text; unresolved. It matters for claims level vs the v0.1.10 premium levels.
- Calibration risk (READ T:05_calibrate.R:88): v0.1.10 STOPS on any shifter cell with zero target ("Cells with zero target").
  v0.2 added regularize_shifters to pool such cells. INFERRED: the 2025 file, with uncapped >400% marketplace reporters, may
  produce an empty cell. Not knowable without running. If it triggers, the fix is a shim (pool the cell) = an empirical-meaning change to flag.

## 3. Can v0.1.10 price enhanced vs statutory in a 2025 base year? (Q2)
No year constant in the choice math. READ: grep of T:05_calibrate, 09_family_calibrate, 10_premium_loop, 01_plan_design, 04_utility,
08_family_utility found no 2026 constants outside comments; year=2026L (00_params.R:45) is used by projection and score_policy only
(16_scenario.R:528 stops if year != 2026, score_policy only; calibrate_baseline and solve_premiums do not check it).
Needed inputs already exist as params or functions (READ T:00_params.R):
- Schedules: applicable_pct_schedules() has `enhanced` and `current_law_2026` (lines 750-768). Same as v0.2 (not in the v0.2 diff).
- Plan prices/designs: prm$tier_ratio_state, tier_ded, tier_c1, tier_moop, tier_share_target are plain fields. cm_apply_real_plans()
  hard-codes the filename exchange_py2026_* (line 707-725), so bypass it: set real_plans=FALSE and assign the fields from the 2025 CSVs
  exactly as v0.2 settings_2025() does. The fields and the tier_ratio() consumer exist in v0.1.10 (10_premium_loop.R:197-200).
- Affordability: prm$affordability_pct exists (default 9.96); override to 9.02.
- Benchmark: person_benchmark() builds a weighted state median of pe_slcsp_tu/age-curve from one-person units, stops if <51 states
  (03_singles_data.R:36-60). Same route v0.2 used for 2025. prem_scale stays 1.
- Poverty guideline: HARD-WIRED to 2025 guidelines. poverty_line_2025() (00_params.R:741-746) has 15650/5500 etc. built in; there is no
  pov_guideline_year in v0.1.10 (added in v0.2 Addendum 1). Used in 03_singles_data.R:80 (reporters' magi_proj), 18_esi_contrib.R:201,232,
  19_displaced_income.R:35. pov_scale cannot fix it: 2024/2025 ratios are 0.9623 (base) vs 0.9782 (per person), so one scalar is inexact.
  Fix: after sourcing R/, redefine poverty_line_2025() in the driver with the 2024 table (US 15060+5380, AK 18810+6730, HI 17310+6190,
  from v0.2 poverty_guidelines(), 00_params.R diff). v0.1.10 lacks cm_check_pov_guideline, so add the same check manually.
- 2026-dollar constants not scaled by esi_prem_growth_2026 in the d72 "flat" mode: esi_ee_contrib_single 1530, esi_ee_contrib_family 7260,
  esi_plan D/M (READ 00_params.R:170-180, 238-241). v0.2 handled this by growth=1 in size_bins mode. For v0.1.10 override to /1.06 or accept
  and disclose. EMPIRICAL-MEANING choice; needs an owner flag.
- Wealth: d72 un_wealth=FALSE and utility_form="2019" (00_params.R:62,162), so wealth_2025.rds is not used.
- Not a 2025 re-fit: v0.1.10 d72 is a different model (2019 CARA utility, beta 8.3e-4, theta 0.0255, offer kappas fitted to 2026
  moments), not v0.2's 2021 log form. Result is an old-model-on-new-data check, as intended.

## 4. D80 graded metrics from v0.1.10 outputs (Q3)
- v0.2 market() (02_backcast_real_world.R:61-100) reads only: S$d (wgt, GESTFIPS, fpl_proj), F$fam$hiu (GESTFIPS, fpl_proj), F$tc$W$MKT/OFF,
  e$sP, e$fP, e$sp$csr, e$fp$csr/csr_sm, and asserts is.null(e$fk). All exist in v0.1.10 (READ T:10_premium_loop.R:109-130 eval_both returns
  sP, fP, sp, fp; T:08_family_utility.R:269-280 fm_type_counts gives N/W by type; T:07_family_data.R uses hiu$fpl_proj). INFERRED: market()
  ports near-verbatim; needs one test run to confirm column names ("mB","SM1B" etc. match, READ fm_alts).
- B1 individual market % = (mkt+off) change; B1 Marketplace >400% uses fpl_proj > 400 (projected FPL, CMS-calibrated for reporters).
- B2 250-400% under silver loading: v0.1.10 has solve_premiums_silver(S,F,prm,sched,base,...,b0) and silver_components (T:10_premium_loop.R:212-260),
  so the "no base surcharge" call b0=list(Rstd=bc$R0, L=0) ports. d72 default silver_load=TRUE (00_params.R:349), so B1 also uses the
  silver-loading loop with base load, as v0.2 does (v0.2 default is also !p2). Funded-CSR arm uses eval_fun, which v0.1.10 supports.
- Universe differences (all INFERRED unless noted): (a) both models count only modeled people; held-constant people (Medicare, other,
  dependent ESI, ESI+Medicaid, disability Medicaid) are excluded (READ T:03_singles_data.R:7-20; v0.2 doc quantifies 0.82M of 21.624M).
  (b) v0.1.10 baseline is calibrated to observed 2025 choices, so the baseline level should match v0.2's construction, but the v0.2 baseline
  sat 3.93M below target for reasons not investigated; v0.1.10 may differ. (c) Below-100% FPL: the base file labels some people Marketplace
  below 100% (fpl_proj_mkt NA/low); neither model prices a credit below 100% for non-reporters (T:cm_single_ptc_base_elig). Report counts
  with and without fpl_proj<100. (d) v0.1.10 has no GNL kernel or 2021 form, so the family nest structure differs from v0.2.

## 5. Fallback: both models on the 2026 base (Q4)
- v0.1.10 already did it. READ: choice_model/analysis/expiration_contrast.R (archive; header lines 1-6) consumes
  choice_model/output/trace_aca_ptc_terms_units.rds, produced from cm_params("d72"), asec2026_persons_v4.rds, current-law-2026 base,
  enhanced scenario, perm offers (T:trace_aca_ptc_terms.R:39-85). The rds is on disk (49 MB, Dec 7). Results (READ,
  results/aca_ptc_reconciliation/expiration_contrast/model_by_fpl.csv; docs/research/results/aca_expiration_contrast_results.md):
  decline enhanced -> current law: total on-exchange under-65 -31.3% (21.29M -> 14.63M); >=400% FPL -62.3% (4.03M -> 1.52M);
  300-400% -35.6%, 250-300% -37.1%. Combined 250-400% = -36.3% (INFERRED arithmetic from the CSV rows).
- Caveats: (i) base is v4 calibrated to the post-expiration 2026 level, so "enhanced" is the counterfactual; v0.2's backcast calibrates
  to enhanced and removes it. Different estimand and sign convention (base/scen vs scen/base). (ii) Includes the offer response
  (perm), absent from v0.2's backcast 1. (iii) Marketplace-only stock, no MKT+OFF figure in the CSV. (iv) No silver-loading 250-400% number.
- Fresh 2026 run without 2025 inputs: calibrate_baseline(p_v4, cm_params("d72"), schedules$current_law_2026), then
  solve_premiums(..., schedules$enhanced, ...). v0.2 has the matching 2026 `bc` already (script line 259-262), so v0.2 would run its
  enhanced scenario on the same base for symmetry. The pre-rebaseline state doc (docs/archive/logs/PROJECT_STATE_2026-12-09_pre-rebaseline.md:54-66)
  gives the headline "full enhanced vs expired" table (insured +3.39M, marketplace +6.66M, benchmark -5.1%), not by FPL.
- B2 on v0.1.10 is this same 2026 base with solve_premiums_silver; v0.2's B2 used the v6_areas file with rating-area benchmarks,
  v0.1.10 would use v4 state-median benchmarks (benchmark construction differs).

## 6. Effort and risks (Q5)
Primary (2025 base):
- Code (INFERRED): one driver script ~100-130 lines: source archive R/ files, settings_2025 analog (about 25 lines, params assigned
  directly), poverty_line_2025 override and guideline check (~15), market()/metric()/silver_loading() ported (~60), CSV writer. No edits to
  archived code. Half a day including debugging.
- Compute (INFERRED, no timing in the archive): v0.2 wall time was 444 s for three calibrations plus loops. v0.1.10 2019 form with eo_setup
  in calibrate_baseline (T:16_scenario.R V0 line) is likely 5-20 minutes per calibration, two calibrations (2025 enhanced; 2026 for B2). Under
  an hour plausible. The only archive timing seen was vintage60437_static.R: "about 1.5 to 2.5 hours" for many arms with refits.
- Risks: zero-target calibration cell stop (section 2); health-spending dollar-year ambiguity; ESI 2026-dollar constants; poverty guideline
  override must be defined AFTER sourcing and before calibrate_baseline; single R process, thread-pin required (project rule), and not while
  the verification run is live.
Fallback (2026 base):
- Reuse path: read model_by_fpl.csv now, effort ~0. Fresh path: ~40-line script, ~15-40 min compute (INFERRED). Risk: estimand mismatch (caveat i).
Materializing the archive without a worktree (Do not do now):
- `git archive archive/v0.1.10-d72 | tar -x -C <dir>` gives 1,148 tracked files. READ: no .Rprofile, no renv, no DESCRIPTION in the archive
  root, so no renv bootstrap. (The renv hazard is only inside references/code_releases/github/, which v0.1.10 reads by path at
  13_projection.R:45 for projection years only; static runs do not need it.)
- Paths are root-relative: data/processed/base_file/*.rds, data/raw/*, choice_model/data/ (tracked, extracted), references/ (13_projection only).
  data/ is gitignored, so the extracted tree has none of it. Create `<dir>/data` as a symlink to the live checkout's data/ (read-only use) and
  run Rscript with cwd = <dir>. Staged 2025 CSVs live in the live checkout's choice_model/output/phase3-inputs/ (gitignored); pass absolute paths.
- No /Users/... absolute paths in archive choice_model/R, config, ops (READ grep). Write outputs to <dir>/choice_model/output or the scratchpad,
  not into the live repo. Do not run the archive's choice_model/ops/run_gates.sh (identity gates need fixtures and long runtimes).
- Do not run R inside references/code_releases/github/ (CLAUDE.md rule); v0.1.10 static runs never touch it.
- Archive's AGENTS.md and CLAUDE.md in the extracted tree are inert.

## Recommended decision for the owner
Run the primary (2025) driver only after the verification run ends; first execute a 2-minute smoke test of calibrate_baseline on the 2025
file to see whether the zero-target stop fires. In parallel, report the existing D34 2026-base numbers as the fallback with the estimand caveat.
Pre-register under D28/D74 before reporting any v0.1.10 backcast score (held-out comparison); no refit to the result.
