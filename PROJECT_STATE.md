# Project State (`PROMPT`)

**Last updated:** 2026-12-06 (Renamed to **PROMPT**, Public Reform Outlay Microsimulation & Premium Testbed, an experimental U.S. health insurance microsimulation; Wave 3 committed `5516479`; Buy-In pre-registration `965a49d`; Wave 4 committed after gates, see `git log`)
**Plan of record:** `docs/NewPath.md`
**Active goal:** Experimental, HISIM2-grounded policy simulator (MediKids S. 5037, ACA subsidies, Public Option, Medicare Buy-In).

> Maintenance rule: keep this file under 150 lines. Overwrite in place when phases advance; log permanent rulings in `DECISIONS.md`.

## 0. Gate status (read first)

- **D66 resolved (2026-12-02):** `ident_legacy`, `ident_new`, and `projid` in `choice_model/ops/run_gates.sh` are re-baselined to `a6a3986` (accepting the two Wave 1 statutory fixes: `03_singles_data.R` `bench_share` and `08_family_utility.R` family PTC cap). Bisection confirmed the Wave 1-2 speedup (`06`, `09`, `10`, `11`) is 100% bit-identical to `aa74f84`, and the two fixes explain 100% of the diff. `test_params.R` remains anchored on `aa74f84`.
- `test_scenario_state.R` permanent-offer PTC snapshot updated to `50.246B` / `37.307B` (decomposition confirmed the `+0.478B` / `+0.353B` shift comes from `03_singles_data.R` `bench_share`, while the family PTC cap lowered own-marketplace PTC by `-0.008B`).
- Wave 4 cleanup fixes applied: tightened `test_medicare_buyin.R` duplicate-variant check, upgraded `mbi_outer_solve()` with safeguarded bracketing + `min_enr = 1,000` unraveling + budget-cliff discontinuity handling (D28 addendum in `mbi_55_prereg.md`), and added `PAR` / `ESI_PLUS_PAR` to `band_deltas()` in `run_medikids_phase_b.R`.

## 1. Current Status by Phase

| Phase | Status | Key Outcome | Primary Doc |
|---|---|---|---|
| Phase 1 (Config & Fast Path) | Done (`v0.9`) | `cm_params()`, exact 1-homogeneous fast projection, 2026-2036 refresh | `docs/research/results/p1_refresh_report.md` |
| Phase 2 (Scenario Engine) | Done | `calibrate_baseline()`, `build_scenario_state()`, `score_policy()` | `docs/research/designs/p2_design.md` |
| Phase 3 (Blind Medicaid Test) | Done (D45) | Switch A **FAIL** (`s_UN = 0.634`); Switch B **PASS** (`0.880`) | `docs/research/preregistrations/p3_preregistration.md` |
| Phase 4 (Ledger, Offers, T3) | Merged OFF | T1 ledger, T2a-d employer upgrades, T3a displaced income, T3d `ECD1` shifter | `docs/research/designs/p4_design.md` |
| Phase 5 (MediKids S. 5037) | Phase A/B done, closed in Wave 4 | MEPS-IC EE+1 (0.653 / 0.681): Stage 1 Fed MCD $40.6B, net $40.2B; full bill Fed MCD $77.1B, net $65.0B, dUN -4.23M. Stage 1 adult (19+) uninsured still +0.27M (parents 26-64). Post-hoc (D28 addendum) | `reviews/2026-12-01_neon_review/03_open_decisions_medikids.md` |
| Base File `v5a` & Seed Noise | Done (D63) | Household-coherent dual draw tested; headline unchanged | `docs/research/results/p5_medikids_v5a_noise_results.md` |
| Public Option (Mahoney) | Tier 1 and Tier 2 done | Tier 2: ESI exit -1.4M / -2.7M; PTC saving 31% / 41% (`psi = 1`); net federal -$57B / -$79B/yr vs EPTC-only | `results/public_option_mahoney_2026-12/tier2/` |
| Medicare Buy-In at 55 | Wave 4 built and run (pre-registered; v1 code error disclosed, v2 rerun) | Headline (FFS + wrap, standalone, PTC on): 2.53M enrollees at $11,513, dUN -1.76M, ACA phi -4.1%, PTC +$5.4B, net federal +$3.2B/yr. No-credit rich pools have no equilibrium | `docs/research/results/mbi_55_results.md` |
| Neon Review & Cleanup | Waves 1-4 done | 5 bugs fixed; -37.4% bit-identical speedup; repo cleaned; HTML briefing and public memo refreshed | `reviews/2026-12-01_neon_review/00_INDEX.md` |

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
| MediKids Phase B | `esi_ee1_tier` (MEPS-IC 0.653 / 0.681), `ecd_cal_mode` / `g_dual` | OFF | `R/00_params.R`, `07`-`09`, `18_ledger.R` | Committed |
| Public Option Tier 1 / 2 | `po_params()`, `po_struct_run()` | Standalone | `R/24_public_option_rf.R`, `25_public_option_struct.R` | Committed |
| Medicare Buy-In | `mbi_on` and 15 `mbi_*` fields | `mbi_on = FALSE` | `R/26_medicare_buyin.R` | Wave 4 |
| Base file dual draw | `HISIM_DUAL_DRAW=hiu` (`v5a`) | `"person"` (`v4`) | `base_file/R/09_medicaid_adjust.R` | Tested, not default |

## 3. Open Owner Decisions

1. **Buy-In credit rule:** the headline pegs the buy-in credit to the ACA silver benchmark, which makes the buy-in free for many people in their 60s and drives the cost. Decide which bill text to score next (peg to the buy-in premium, or a 55-64 benchmark).
2. **Phase 4 `p4` default preset:** `T2a` + `T2c firm_avg` + `T2d` (keep `T2b = "flat"`) after projection-year wiring.
3. **Base file `v5` consolidation:** ship `dual_draw = "hiu"` with 3-5 seed SDs.
4. **Public release gates (D33, D34):** dollar tables stay unpublishable until the above-400% FPL entrant mix and PTC cost overshoot are resolved.

## 4. Next Steps

1. Owner ruling on the buy-in credit rule; then add a buy-in arm with the credit pegged to the buy-in premium (new pre-registration).
2. Buy-In: employer offer response, induced utilization, 10-year FY path, and full gate rerun (`run_gates.sh`).
3. MediKids Phase C: parent-level decomposition of the +0.27M adult uninsured rise; 10-year FY2027-2036 ledger; Base File `v5`.

## 5. Where things are

- Bootstrap: `AGENTS.md`, this file, `DECISIONS.md`, `choice_model/README.md`.
- Gates: `bash choice_model/ops/run_gates.sh <scratch>` (~45 min); fast: `choice_model/tests/test_params.R`.
- Session history: `docs/archive/logs/timeline_s1_p5.md` and `PROGRESS_PLAN_v1_2026-12-01.md` (archived in `a6a3986`).
