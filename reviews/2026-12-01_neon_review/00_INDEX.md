# Gemini 4 Neon Review: `cracking_HISIM2` (2026-12-01 / 2026-12-02)

Comprehensive, verified audit and Waves 1–3 execution package covering the `cracking_HISIM2` codebase, CBO HISIM2 fidelity, open decisions and MediKids (S. 5037) scoring, Public Option / Medicare Buy-In / Neale Mahoney replication, and repository cleanup. Waves 1–2 are committed at `a6a3986`, Wave 3 at `5516479`; Wave 4 (MediKids Phase B closure, Medicare Buy-In at 55) is committed after its gate run. Gate status: identity gates report DIFFERENT against `aa74f84` since `a6a3986` (Wave 1 PTC-cap and off-dominance fixes; owner decision D66); Waves 3-4 are IDENTICAL against `a6a3986`.

- **Interactive Standalone Briefing:** [neon_review.html](./neon_review.html) (self-contained HTML dashboard with Execution Tracker and all five reports)

## Reports & Execution Status

| # | Document | Scope | Review | Waves 1–4 Execution |
|---|---|---|---|---|
| 1 | [01_code_audit.md](./01_code_audit.md) | Code correctness vs. `hisim2_spec/`, silent bugs, unit tests, profiling (`gnl_probs()` = 80% of calibration) | PASS | **Done (`a6a3986`):** 5 bugs fixed (Bronze PTC spillover, singles `bench_share`, `run_families.R` `off_dominance`, `18_ledger.R` 2026 KFF inflation, `solve_premiums` guards); `06_gnl.R`/`09_family_calibrate.R`/`11_employer_offers.R` speedup **-37.4%** (91.15s to 57.07s, bit-identical) |
| 2 | [02_hisim2_alignment.md](./02_hisim2_alignment.md) | Module-by-module CBO HISIM2 scorecard, Three Weakest Points, Tier 1–3 upgrade roadmap | PASS | Guides structural priorities (`v5` base file, MEPS-IC `EE+1` verification, `2021` log utility) |
| 3 | [03_open_decisions_medikids.md](./03_open_decisions_medikids.md) | Open-decisions audit + Phase A–C MediKids (S. 5037) fix plan | PASS | **Done (Phase A `a6a3986`, Phase B Wave 3):** Phase A (6 switches) collapsed full-bill Fed MCD to `$91.6B/yr`; Phase B (`EE+1` + `ECD1` shifter `g_dual = -$828.5`) cut Stage 1 duals `+26.7M -> +12.3M`, fixed `dESI` flip (`+0.64M -> -0.19M`), Stage 1 Fed MCD `$40.4B/yr`, Full Bill Fed MCD `$76.8B/yr` (net `$65.2B-$76.7B`, `dUN = -4.24M`). **Wave 4:** EE+1 verified against MEPS-IC 2025 (contribution 0.653, premium 0.681; Stage 1 net $40.2B, full bill net $65.0B); Stage 1 adult (19+) uninsured rise persists at +0.27M (parents 26-64); D28 addendum filed. Outputs in `results/medikids_2026-11/{phase_a,phase_b,phase_b_wave4}/` |
| 4 | [04_public_option_and_mahoney.md](./04_public_option_and_mahoney.md) | Tier-1/Tier-2 Public Option & Medicare Buy-In at 55 blueprints + Neale Mahoney (Nov 10, 2026) replication | PASS | **Done (Tier 1 `a6a3986`, Tier 2 Wave 3):** `24_public_option_rf.R` + 16-cell Mahoney grid; `25_public_option_struct.R` separates `MKT` from commercial `OFF`, cutting ESI exit `-5.1M/-9.1M -> -1.4M/-2.7M` (`OFF` `-0.1M/-0.2M`), PTC saving `31.2%/40.9%` (`psi=1`) / `16.2%/21.5%` (`psi=0.5`), net federal `-$57B/-$79B/yr`. Outputs in `results/public_option_mahoney_2026-12/{,tier2/}`. **Wave 4:** `26_medicare_buyin.R` (pre-registered, v1 code error disclosed, v2 rerun): headline 2.53M enrollees, dUN -1.76M, PTC +$5.4B, net federal +$3.2B/yr; the credit peg drives the cost; no-credit rich pools have no equilibrium. Outputs in `results/medicare_buyin_2026-12/` |
| 5 | [05_repo_cleanup_and_ai_ergonomics.md](./05_repo_cleanup_and_ai_ergonomics.md) | Git bloat & token-overhead audit, code/test migration guards, 5-stage cleanup plan | PASS | **Done (`a6a3986`):** Tracked files cut **1,982 to 712 (-64.1%)**; `choice_model/output/` tracked **1,354 to 0**; 5-file bootstrap stack cut context **-94.5%** (~114.7k to ~6.4k tokens); duplicate `analysis_cache/` (-59 MB) removed; `test_params.R:125` updated and passing |

## Cross-Report Reconciliation

- **`T2b` in the `p4` preset (`02_hisim2_alignment.md` vs. `03_open_decisions_medikids.md`):**
  - `02_hisim2_alignment.md` (Tier 1.1) includes `T2b = "size_mean"` in a unified `p4` preset, whereas `03_open_decisions_medikids.md` (OD-1) recommends keeping `T2b = "flat"` because `size_mean` distorts pooled family shifters.
  - **Recommended resolution:** Keep `T2b = "flat"` in the default `p4` preset (`T2a` + `T2c firm_avg` + `T2d`, after fixing projection-year scaling and OASDI wage cap), and revisit `T2b` after MEPS-IC verification of the `EE+1` tier.

## Wave 5 Next Steps

1. **Owner decision D66:** re-baseline the identity reference to `a6a3986` (and refresh the `test_scenario_state` snapshot), or put the Wave 1 PTC-cap fix behind a default-OFF switch.
2. **Medicare Buy-In:** score the credit pegged to the buy-in premium (new pre-registration), add employer offer response and induced utilization, fix unraveling detection.
3. **MediKids Phase C:** decompose the +0.27M parent uninsured rise; 10-year FY2027-2036 ledger with phase-in; Base File `v5`.
