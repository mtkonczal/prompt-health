# Wave 4 Execution Handoff (`cracking_HISIM2`)

Self-contained prompt to execute Wave 4 end to end in `/Users/mtkonczal/Documents/command_line_AI_projects/cracking_HISIM2`.

---

## 0. Bootstrap & Context

Read these four files first (total ~21 KB, <5.5k tokens):
1. `AGENTS.md` (hard scientific, git, and compute rules: default-OFF switches bit-identical to `aa74f84`, D28 pre-registration, 1 thread-pinned R process at a time, no worktrees, no em dashes in prose).
2. `PROJECT_STATE.md` (current status across Phases 1-5 and Waves 1-3).
3. `DECISIONS.md` (compact D1-D63 index).
4. `reviews/2026-12-01_neon_review/00_INDEX.md` (index of all 5 Neon review reports and Wave 1-3 deliverables).

**Repository state at handoff:**
- **Waves 1-2 are committed** on `main` at `a6a3986` (5 code bug fixes, -37.4% bit-identical `gnl_probs()`/setup speedup, MediKids Phase A, Tier-1 Public Option `24_public_option_rf.R`, repo cleanup, and lean bootstrap docs).
- **Wave 3 is complete and verified on the working tree (uncommitted on `main`):**
  - MediKids Phase B (`EE+1` tier + `ECD1` dual shifter `g_dual = -$828.5`; outputs in `results/medikids_2026-11/phase_b/`).
  - Tier-2 Structural Public Option (`choice_model/R/25_public_option_struct.R` + `choice_model/analysis/run_public_option_tier2.R`; outputs removed 2026-12-08 with the Mahoney public-option material; being replaced by a plan-choice public option, see `docs/research/designs/public_option_choice_design.md`).
  - Refreshed `reviews/2026-12-01_neon_review/neon_review.html`, `00_INDEX.md`, `PROJECT_STATE.md`, and public briefing `hisim2_public_memo.html` (if landed on disk).
- **Protected paths (never break):** `base_file/R/06_taxes_eligibility.R` (MD5 cache key), `references/code_releases/github/` (never run R there), `choice_model/R/` directory path (`run_gates.sh` uses `git archive aa74f84 choice_model/R`), `choice_model/analysis/archive/t9_prelude.R` (`test_params.R:215`), and `docs/research/session15/session15d_t9_report.md` (`test_params.R:125`).

---

## Step 1: Full Verification Gate (~40 min) & Wave 3 Commit

1. **Launch the full gate suite** as a background command (do NOT poll in a loop; wait for completion notification, or set a single `NotificationTimeoutSeconds` of 2700):
   ```bash
   bash choice_model/ops/run_gates.sh /tmp/hisim_gates_wave3
   ```
2. **Verify pass criteria** once it finishes:
   ```bash
   cat /tmp/hisim_gates_wave3/gate_logs/rc.txt
   grep -h "IDENTICAL\|DIFFERENT" \
     /tmp/hisim_gates_wave3/gate_logs/ident_legacy.log \
     /tmp/hisim_gates_wave3/gate_logs/ident_new.log \
     /tmp/hisim_gates_wave3/gate_logs/projid.log | sort | uniq -c
   ```
   - Every row in `rc.txt` must exit `0`.
   - `ident_legacy`, `ident_new`, and `projid` must report `IDENTICAL` (zero `DIFFERENT`).
3. **Git hygiene check before committing Wave 3:**
   ```bash
   git status --short
   git ls-files choice_model/output | wc -l   # Must be 0
   ```
   Confirm zero `.rds`, `.log`, `.progress`, `.time`, `.done`, or raw run `.csv` files in `choice_model/output/` are staged or tracked.
4. **Commit Wave 3 on `main` (do NOT push):**
   ```bash
   git add -A
   git commit -m "Wave 3: MediKids Phase B (EE+1, ECD1 dual shifter), Tier-2 structural Public Option, HTML refresh"
   ```

---

## Step 2: MediKids Phase B Closure

Address the three open governance and empirical items flagged in `reviews/2026-12-01_neon_review/03_open_decisions_medikids.md` (`## Wave 3 MediKids Phase B Results`):

1. **Verify the `0.70` `EE+1` premium and contribution ratio against public MEPS-IC tables:**
   - Check MEPS-IC (2024/2025 private-sector national tables for single, employee-plus-one, and family total premiums and employee contributions) and compare against KFF EHBS 2025 (`choice_model/data/kff_ehbs_2025_esi_contrib.csv`).
   - Confirm whether `EE+1 / Family` is closer to `0.70` (total premium) vs. the exact MEPS-IC employee-contribution ratio. If the verified MEPS-IC ratio differs materially, parameterize it cleanly in `choice_model/R/00_params.R` (default OFF; add any new field to `new_fields` in `choice_model/tests/test_params.R`) and record the exact MEPS-IC table citation.
2. **Add adult (19+) uninsured spillover output to `choice_model/analysis/run_medikids_phase_b.R`:**
   - Wire `p5_age_coverage()` (`choice_model/R/23_age_coverage.R`) into `run_medikids_phase_b.R` so Stage 1 (`0-18`) and Full Bill (`0-25`) output explicit age-band coverage deltas (`0-18`, `19-25`, `26-64`, `19+`) in `results/medikids_2026-11/phase_b/p5_medikids_phase_b_summary.csv`.
   - Re-run `OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/run_medikids_phase_b.R` (~6.5 min) and confirm whether `EE+1` eliminates the spurious Stage 1 adult (`19+`) uninsurance spike.
3. **File a dated D28 pre-registration addendum:**
   - Write `docs/research/preregistrations/p5_medikids_phase_ab_addendum_2026-12-02.md` documenting why Phase A (19-25 age cost, anchored income-decay taste rule, `ECD1` wraparound, on-/off-budget & state CHIP ledger) and Phase B (`EE+1` tier, `ECD1` dual shifter `g_dual`) were post-hoc refinements, listing exact mechanisms, parameter sources, and what remains unverified (e.g., voluntary vs. auto-enrollment crowd-out, 10-year phase-in).

---

## Step 3: Medicare Buy-In at Age 55 (`choice_model/R/26_medicare_buyin.R`)

Implement the blueprint in the Wave 4 blueprint in `reviews/2026-12-01_neon_review/` (report 04, Section 4) behind strict default-OFF switches (note: `25_public_option_struct.R` already uses number 25, so name the new module `choice_model/R/26_medicare_buyin.R`):

1. **MEPS service-category spending split (`A_AGE %in% 55:64`):**
   - Disaggregate local MEPS-HC 2023-24 spending for ages 55-64 by spending state `g` (`1..16`) into 4 categories: Inpatient Hospital (Part A), Outpatient + Physician (Part B), Prescription Drugs (Part D), and Other/Dental/Vision.
   - Store as a small tracked lookup table in `choice_model/data/meps_55_64_service_shares.csv` (with build script in `choice_model/data_build/`) so `base_file/R/06_taxes_eligibility.R` is untouched and existing base files need no rebuild.
2. **Medicare benefit & OOP engine (`oop_medicare(S_cat, design)` in `26_medicare_buyin.R`):**
   - Support three benefit designs: (i) `ffs_bare` (Part A ~$1,676 deductible, Part B ~$257 deductible + uncapped 20% coinsurance, Part D ~$590 deductible + $2,100 IRA Rx OOP cap), (ii) `ffs_medigap` (FFS + Medigap Plan G premium/AV or statutory OOP cap, ~80-85% AV), and (iii) `ma_integrated` (Medicare Advantage-style integrated plan with ~$5,000-$6,000 MOOP).
   - Compute exact `E[OOP]` and `Var[OOP]` (and state costs `O` for 2021 utility) over `hs_spend_1..16` with CBO WP 2020-08 Medicare-to-commercial price compression (hospitals ~225-245%, physicians ~145-161%, Rx ~105-115%; FFS admin 2-4%, MA admin 8-10%).
3. **COBRA & retiree-ESI pricing for 55-64 policyholders (default OFF):**
   - Using existing base-file `PEMLR` (1.49M retired, 0.26M unemployed 55-64 ESI policyholders in `asec2026_persons_v4.rds`), add default-OFF `mbi_cobra_retiree = FALSE` pricing:
     - `is_cobra_proxy = (NOW_OWNGRP == 1 & PEMLR %in% 3:4)` priced at 102% of 2026-inflated full KFF ESI premium.
     - `is_retiree_esi = (NOW_OWNGRP == 1 & PEMLR == 5)` priced at configurable retiree contribution share (default 50%, sensitivity 30%-70%).
   - Keep existing under-65 Medicare (`cov_medicare_adj == 1`, 3.26M in 55-64) held constant.
4. **Choice set & mixed-age family split patterns:**
   - Add `MBI` alternative for singles aged `>= mbi_min_age` (default `55L`, `lawful_present`).
   - For multi-person HIUs with at least one 55-64 adult (especially mixed-age couples, e.g., 58 + 52), add modular split-couple alternatives (`MBI_1 + MKT_2`, `MBI_1 + ESI_2`, `MBI_both`) using the same composite hook pattern as `mBk` so `fm_alts` remains tractable and bit-identical when OFF.
5. **2-D two-pool equilibrium solver `(phi_aca, phi_mbi)`:**
   - Support `mbi_pool = c("standalone_55_64", "pooled_65p")` and `mbi_ptc_elig = TRUE`.
   - For `standalone_55_64`, jointly solve `phi_aca` (silver-loaded ACA single risk pool, which improves as 55-64 exits) and `phi_mbi` (actuarially fair 55-64 Buy-In pool, subject to within-cohort adverse selection) via nested `uniroot` or damped fixed-point iteration with explicit convergence logging.
6. **Federal budget ledger & default-OFF parameter plumbing:**
   - Add default-OFF `mbi_*` fields to `choice_model/R/00_params.R` and register all of them in `new_fields` in `choice_model/tests/test_params.R`.
   - Extend `ledger_compute()` (or add `mbi_ledger()`) to report: Buy-In premium receipts vs. medical outlays (net subsidy if `pooled_65p`), PTCs applied to Buy-In, secondary under-55 ACA PTC savings from risk-pool improvement, ESI tax-exclusion offset (on-budget vs. off-budget OASDI), and retiree-ESI crowd-out memo.
7. **Companion runner & unit test:**
   - Write `choice_model/tests/test_medicare_buyin.R` (register in `choice_model/ops/run_gates.sh`) verifying OFF-path bit-identity, `oop_medicare()` hand-checked arithmetic, and 2-D convergence.
   - Write `choice_model/analysis/run_medicare_buyin.R` running a structured sensitivity grid (`ffs_medigap` vs. `ma_integrated` vs. `ffs_bare`; `standalone_55_64` vs. `pooled_65p`; `mbi_ptc_elig` TRUE/FALSE; retiree share 30%/50%/70%) and saving curated CSVs to `results/medicare_buyin_2026-12/`.

---

## Step 4: Final Sync, Gates & Wave 4 Commit

1. **Update documentation (all concise, zero em dashes):**
   - Append `## Wave 4 MediKids Phase B Closure` to `reviews/2026-12-01_neon_review/03_open_decisions_medikids.md`.
   - Append `## 9. Wave 4 Medicare Buy-In at 55 Results` to the Wave 4 blueprint report in `reviews/2026-12-01_neon_review/` (report 04).
   - Overwrite `PROJECT_STATE.md` in place (keep under 150 lines) and update `reviews/2026-12-01_neon_review/00_INDEX.md`.
   - Refresh `reviews/2026-12-01_neon_review/neon_review.html` and `hisim2_public_memo.html` (if present), and visually verify in Chromium at 1366x900.
2. **Run fast tests, then full gate suite:**
   ```bash
   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_params.R
   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_core.R
   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_ledger.R
   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_medicare_buyin.R
   bash choice_model/ops/run_gates.sh /tmp/hisim_gates_wave4
   ```
   Confirm zero nonzero exits in `rc.txt` and `IDENTICAL` on `ident_legacy`, `ident_new`, and `projid`.
3. **Commit Wave 4 cleanly on `main` (do NOT push):**
   - Confirm `git ls-files choice_model/output | wc -l` is `0`.
   - Commit with a clear summary of Step 2 (MediKids Phase B closure) and Step 3 (Medicare Buy-In at 55).
