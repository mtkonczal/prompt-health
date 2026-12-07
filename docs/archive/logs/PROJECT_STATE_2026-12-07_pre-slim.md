# Project State (`PROMPT`: Prompt-coded Reform Outlay Microsimulation & Policy Testbed)

**Last updated:** 2026-12-07 (D34 observed PY2024 enhanced-credit cost check complete. Original $26.99B gross excess reverses to an $18.89B shortfall at state-anchored PY2024 prices and an $8.88B shortfall using the national premium change. Separate June 2024 CBO-vintage below-400% credit-per-entrant check pending. MediKids family composite audit still blocks MediKids magnitudes.)
**Broader project plan:** `docs/NewPath.md` (extended by the Owner-approved 5-step roadmap `D68`)
**Active goal:** Experimental, HISIM2-grounded policy simulator (MediKids S. 5037, ACA subsidies, Public Option, Medicare Buy-In).

**Current research priorities:** [Research path](path.html) is the source of truth. Current work is the national enhanced-credit comparison across CBO vintages, starting with June 2024 and September 2025 on the common 2026–34 window. The older D34 diagnostic queue is parked.

> Maintenance rule: keep this file under 150 lines. Overwrite in place when phases advance; log permanent rulings in `DECISIONS.md`.

## 0. Gate status (read first)

- **D66 resolved (2026-12-02):** `ident_legacy`, `ident_new`, and `projid` in `choice_model/ops/run_gates.sh` are re-baselined to `a6a3986` (`test_params.R` anchored on `aa74f84`).
- **D73 (`d72` default):** gates re-baselined for the new default (`ident_d72`, `projid_d72` added); `ident_legacy` (`p2`), `ident_new` (`s14`, frozen) and `projid` (`s14`) unchanged and IDENTICAL; 30 steps exit 0 under UTF-8. All results before D73 are old-spec (`s14`/`p4s14`).
- **Step 2b (`D70`):** `oep_trim_realloc` (default `"proportional"`, bit-identical) in `base_file/R/11_marketplace_adjust.R`; `test_oep_trim_realloc.R` added to `run_gates.sh`; full suite run under UTF-8 before commit (see commit message).
- **Step 2 (`D69`):** `fm_pool_zero_cells()` fix in `R/09_family_calibrate.R` (no-op on `v4`), `test_fam_cell_pool.R` and `test_p4_preset.R` added to `run_gates.sh`; full suite run before the Step 2 commit (see commit message).
- **Step 1 (`6bdfc0e` + results commit):** Added `mbi_ptc_peg = "aca_silver"` (default, bit-identical) / `"mbi_premium"` in `R/00_params.R` and `R/26_medicare_buyin.R`, pre-registered (`mbi_55_peg_prereg.md`), ran 8-cell grid (`mbi_55_peg_results.md`), and verified `run_gates.sh` cleanly.

## 1. Current Status by Phase

| Phase | Status | Key Outcome | Primary Doc |
|---|---|---|---|
| Phase 1 (Config & Fast Path) | Done (`v0.9`) | `cm_params()`, exact 1-homogeneous fast projection, 2026-2036 refresh | `docs/research/results/p1_refresh_report.md` |
| Phase 2 (Scenario Engine) | Done | `calibrate_baseline()`, `build_scenario_state()`, `score_policy()` | `docs/research/designs/p2_design.md` |
| Phase 3 (Blind Medicaid Test) | Done (D45) | Switch A **FAIL** (`s_UN = 0.634`); Switch B **PASS** (`0.880`) | `docs/research/preregistrations/p3_preregistration.md` |
| Phase 4 (Ledger, Offers, T3) | Merged OFF | T1 ledger, T2a-d employer upgrades, T3a displaced income, T3d `ECD1` shifter | `docs/research/designs/p4_design.md` |
| Phase 5 (MediKids S. 5037) | Phase A/B done | MEPS-IC EE+1 (`0.653 / 0.681`): Stage 1 Fed MCD `$40.6B`, net `$40.2B`; full bill Fed MCD `$77.1B`, net `$65.0B`, `dUN -4.23M`. Stage 1 adult (19+) uninsured `+0.27M` | `reviews/2026-12-01_neon_review/03_open_decisions_medikids.md` |
| Base File `v5a` & Seed Noise | Done (D63) | Household-coherent dual draw tested; headline unchanged | `docs/research/results/p5_medikids_v5a_noise_results.md` |
| Public Option (Mahoney) | Tier 1 and Tier 2 done | Tier 2: ESI exit `-1.4M / -2.7M`; PTC saving `31% / 41%` (`psi = 1`); net federal `-$57B / -$79B/yr` vs EPTC-only | `results/public_option_mahoney_2026-12/tier2/` |
| Medicare Buy-In at 55 | Wave 4 + Step 1 peg arm done | Wave 4 (`aca_silver`): `2.53M` at `$11,513`, `dUN -1.76M`, net `+$3.2B/yr`. Step 1 (`mbi_premium`): `0.74M` at `$13,240`, `dUN -0.61M`, `0%` singles `$0`-prem, `dPTC -$0.01B`, net `-$0.89B/yr` | `docs/research/results/mbi_55_peg_results.md` |
| Step 2: Base File `v5` + `p4` | Done (D69), not default | `v5 + p4`: 400%+ entrants `3.29M` (CBO `3.5M`) but dPTC `$54.7B` (CBO `$34B-$38B`), <400% `4.34M`; OEP trim raises offer drops `2.73M -> 4.00M` (decomposed in Step 2b). `2021` utility: dPTC `$34.3B` via less entry, per-head credit `+28%`. D34 open | `docs/research/results/step2_v5_p4_d34_results.md` |
| Step 2b: OEP-trim decomposition | Done (D70) | Trim raises offer drops via projected-income attribution (calibrated MKT shifters rise; holders inherit them; size of the shifter rise only partly explained), not cell reassignment; artifact under the trim's own rationale. No trim in headline; `v4` headline + `v5_notrim` sensitivity; no `kappa` refit; `v5` 400%+ gain withdrawn | `docs/research/results/step2b_oep_trim_decomp_results.md` |
| Phase 5 governance drafts | Drafted (Step 5 prep) | Statute checklist, code-review checklist, reviewer briefing (D34 section to fill); values read from code, none verified against primary sources | `docs/research/designs/p5_governance_*.md` |
| Neon Review & Cleanup | Waves 1-4 done | 5 bugs fixed; `-37.4%` bit-identical speedup; repo cleaned; HTML briefing refreshed | `reviews/2026-12-01_neon_review/00_INDEX.md` |

## 2. Active Default-OFF Switches

| Module | Switch | Default | Code | Status |
|---|---|---|---|---|
| T1 Federal Ledger | Always computed in `score_policy()$ledger` | On (accounting) | `R/18_ledger.R` | 2026 KFF inflation (`1.06`) |
| T2b Firm-size ESI contrib | `esi_contrib_mode` | `"flat"` | `R/18_esi_contrib.R` | Merged OFF |
| T2a Wage pass-through | `esi_passthrough` | `FALSE` | `R/18_esi_contrib.R` | Merged OFF |
| T2c Coworker mixing | `offer_mix` | `"own_cell"` | `R/11_employer_offers.R` | Merged OFF |
| T2d Two-way offers | `offer_two_way` | `FALSE` | `R/11_employer_offers.R` | Merged OFF |
| T3a Displaced income | `displaced_income` | `"none"` | `R/19_displaced_income.R` | Merged OFF |
| T3d `ECD1` own shifter | `fam_ecd_shifter` | `FALSE` | `R/07`-`09` | Merged OFF (D37a open) |
| Stage 2 Nondep 19-25 | `sg_par` (Route S) | `FALSE` | `R/21_nondep_par.R`, `22_nondep_par_scenario.R` | Merged OFF |
| MediKids Phase A (6 switches) | 19-25 cost, decay taste rule, `ECD1` wraparound, budget split, state CHIP | All OFF | `R/00_params.R`, `16_scenario.R`, `18_ledger.R` | Committed |
| MediKids Phase B | `esi_ee1_tier` (MEPS-IC `0.653 / 0.681`), `ecd_cal_mode` / `g_dual` | OFF | `R/00_params.R`, `07`-`09`, `18_ledger.R` | Committed |
| Public Option Tier 1 / 2 | `po_params()`, `po_struct_run()` | Standalone | `R/24_public_option_rf.R`, `25_public_option_struct.R` | Committed |
| Medicare Buy-In | `mbi_on`, `mbi_ptc_peg` (`"aca_silver"`), 15 other `mbi_*` fields | `mbi_on = FALSE` | `R/26_medicare_buyin.R` | Wave 4 + Step 1 |
| Base file dual draw | `HISIM_DUAL_DRAW=hiu` (`v5a`) | `"person"` (`v4`) | `base_file/R/09_medicaid_adjust.R` | Tested, not default |
| Base file `v5` | `cbo_ihs_insured`, `stage2_ss_area`, `oep_100_150_target`, `oep_trim_realloc` (`base_file/build_v5.R`) | `v4` path | `base_file/R/02`, `10`, `11` | Built (D69), not default |
| Employer preset `p4` | `cm_params("p4")`, `esi_passthrough_oasdi_cap` | `s14` / `FALSE` | `R/00_params.R`, `18_esi_contrib.R`, `13`/`13b` projection | Built (D69), not default |

## 3. Broader 5-Step Roadmap (`D68`)

This roadmap records broader project plans and their status. Use [the research path](path.html) to decide what work to pursue now.

1. **Step 1 (Done):** Buy-In credit-peg arm (`mbi_ptc_peg = "mbi_premium"` + `enhanced` PTC comparison).
2. **Step 2 (Done, D69) and 2b (Done, D70):** `v5` + `p4` built and scored; OEP-trim effect decomposed and ruled an artifact (no trim in headline runs). D34 open. 2025-2026 income uprating still deferred (protected `06_taxes_eligibility.R`). Optional follow-on: a "remove" trim variant (memo section 5).
3. **Step 3 (In progress):** C1 done (`4e80e0f`, `docs/research/results/step3_c1_medikids_parents_results.md`): Stage 1 adult 19+ uninsured `+0.37M` under `d72`, genuine (unbundling ~1/2, pool premium ~1/3, fixed credit contribution ~1/5); Fed Medicaid `$38.2B`; dUN `-1.35M` to `-1.55M` by target vintage. **Next (blocker for MediKids magnitudes):** pre-registered audit of the composite `mk_family_alt` (children's own plan at child age-rating and correct credit; `mk_lambda` grid; R2/R3 on composite utilities); switching it off moves adult +0.37M to +0.90M. Then C2 (19-25 `DUAL`), C3 (`2021` log utility), C4 (10-year ledger). Original plan + `v5_notrim` sensitivity (parent `+0.27M` decomposition, 19-25 single `DUAL`, rebuild `v5_notrim` noise seeds + 3-5 seed check, 10-year FY2027-2036 phase-in ledger, `2021` log-utility sensitivity).
4. **Step 4:** Buy-In employer offer response, induced utilization, and 10-year FY2027-2036 path on `v4` headline with `v5_notrim` sensitivity (`D70`); before it, firm-size offer elasticities vs. Gruber and Lettau (2004) and the "remove" trim variant (`D71`).
5. **Step 5:** Phase 5 governance package. Drafts exist (`docs/research/designs/p5_governance_*.md`); they flag 10 possible statutory discrepancies (e.g., CSR keyed on `ptc > 0`, PCE vs. CPI-U poverty indexing, EE+1 firewall tier) and `test_core.R` / `test_ledger.R` missing from `run_gates.sh`. Human verification not done.

## 4. Where things are

- Bootstrap: `AGENTS.md`, this file, `DECISIONS.md`, `choice_model/README.md`.
- Gates: `bash choice_model/ops/run_gates.sh <scratch>` (~45 min); fast: `choice_model/tests/test_params.R`.
- D34 ACA diagnostic (open): the earlier CBO-vintage reconciliation finds a $10.51B gross PTC gap, $8.37B on added enrollees ($5.64B below 400%, $2.73B at 400%+). Trace cleared the credit formula (two small statutory errors). PY2024 CMS stock test fails on 400%+ share and bronze, PY2025-26 expiration and state paid-enrollment contrasts pass in level (weakened), and ACS checks support the 400%+ stock's 50-64 share but leave high-income entrant size and age unresolved. The PY2026 current-law 400%+ level is targeted (v4 fits projected-income shares to PY2026 OEP). The observed PY2024 gross stock payment check at standard 2026 prices is $150.66B vs. $123.67B CMS. Fixed observed PY2024 state prices give $104.78B (17.87M recipients at $488.55/month vs. 19.53M at $527.64). Scaling with the national PY2024/PY2026 benchmark ratio gives $114.79B (18.17M at $526.40); recipient exposure explains nearly all of this arm's residual. The price bridge retains 2026 population and model inputs and tests gross stock payments. See `docs/research/results/aca_py2024_cost_results.md`. The separate CBO-vintage below-400% per-entrant check at `prem_scale` 0.85/0.89/0.92 remains pre-registered and unrun (`docs/research/decisions/aca_credit_vintage_decisions.md`); the incremental cost gap remains open. See `docs/research/decisions/d34_reframe_decisions.md` and `docs/research/results/d34_working_notes/hypothesis_tracker.md`.
- Public release gate (`D33`, `D34`): dollar tables stay unpublishable until above-400% FPL entrant mix / PTC cost overshoot are resolved or bounded.
